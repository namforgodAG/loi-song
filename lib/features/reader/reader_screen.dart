import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/default_bibles.dart';
import '../../data/mock/cross_references_data.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/book.dart';
import '../../data/state/community_store.dart';
import '../../data/state/library_store.dart';
import 'models/cross_reference.dart';
import 'models/epub_document.dart';
import 'models/reader_settings.dart';
import 'services/cross_library_search.dart';
import 'services/epub_paginator.dart';
import 'services/epub_parser.dart';
import 'services/reader_storage.dart';
import 'services/tts/bible_reference_tts_normalizer.dart';
import 'services/tts/device_tts_engine.dart';
import 'services/tts/global_audio_store.dart';
import 'services/tts/tts_controller.dart';
import 'services/tts/tts_engine.dart';
import 'services/tts/tts_settings_store.dart';
import 'widgets/cross_reference_sheet.dart';
import 'widgets/original_document_view.dart';
import 'widgets/page_curl_view.dart';
import 'widgets/quote_share_sheet.dart';
import 'widgets/reader_settings_sheet.dart';
import 'widgets/reader_toc_sheet.dart';
import 'widgets/transparent_footnote_dialog.dart';
import 'widgets/tts_player_bar.dart';
import 'widgets/voice_picker_sheet.dart';

/// Màn hình đọc sách tích hợp:
/// - **Đọc EPUB chuẩn Apple Books**: phân trang CSS Multi-Column trong chế độ `Gốc`,
///   phân trang thông minh `keep-with-next` + cuộn giấy 3D trong chế độ `Êm`, chú thích pop-up tại chỗ.
/// - **Nghe sách kiểu Lazibook**: nghe xuyên suốt toàn app (`GlobalAudioStore`), tự chuyển chương,
///   tải trước đoạn kế tiếp, hẹn giờ tắt giảm âm lượng dần, chạm đoạn nào "Nghe từ đây", Audio Bookmark.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.book,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    this.initialChapterIndex,
    this.ttsEngine,
    this.communityStore,
    this.libraryStore,
    this.voiceName,
    this.onQuoteSentToGroup,
    this.ttsSettingsStore,
    this.globalAudioStore,
  });

  final Book book;
  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final int? initialChapterIndex;
  final TtsEngine? ttsEngine;
  final CommunityStore? communityStore;
  final LibraryStore? libraryStore;
  final String? voiceName;
  final VoidCallback? onQuoteSentToGroup;
  final TtsSettingsStore? ttsSettingsStore;
  final GlobalAudioStore? globalAudioStore;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  EpubDocument? _document;
  String? _error;
  bool _loading = true;
  bool _showChrome = true;
  bool _useOriginalDesign = false;

  ReaderSettings _settings = const ReaderSettings();
  int _chapterIndex = 0;
  int _pageIndex = 0;
  int _webPageIndex = 0;
  int _webTotalPages = 1;
  bool _webStartAtLastPage = false;
  List<ReaderBookmark> _bookmarks = [];
  Map<String, ReaderHighlight> _highlights = {};

  late final PageController _pageController;
  final ScrollController _scrollController = ScrollController();
  late TtsController _ttsController;
  bool _ownsTtsController = true;
  final Map<String, GlobalKey> _blockKeys = {};

  List<BookPageSlice> _pages = const [];
  String _pagesKey = '';

  String _lastVoiceSignature = '';

  // Theo dõi 2 ngón tay để phóng to / thu nhỏ cỡ chữ mượt ở chế độ Êm (không xung đột cuộn 1 ngón).
  final Map<int, Offset> _activePointers = {};
  double? _pinchStartDistance;
  double _pinchStartFontSize = 17.5;

  List<Book> get _allLibraryBooks =>
      widget.libraryStore?.books ?? MockData.books;

  String get _voiceSignature {
    final s = widget.ttsSettingsStore;
    if (s == null) return '';
    return '${s.provider.name}|${s.voiceId}|${s.serverUrl}|${s.apiKey}|${s.deviceVoiceName}';
  }

  String get _voiceLabel =>
      widget.ttsSettingsStore?.shortLabel ??
      '${_ttsController.voiceName} · Miền Nam';

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _ttsController = TtsController(
      engine: widget.ttsEngine ??
          widget.ttsSettingsStore?.buildEngine(bookId: widget.book.id) ??
          DeviceTtsEngine(),
      bookTitle: widget.book.title,
      author: widget.book.author,
      chapterTitle: widget.book.title,
      voiceName:
          widget.voiceName ?? widget.ttsSettingsStore?.voiceId ?? 'Thục Đoan',
    );
    _ttsController.onActiveBlockChanged = _scrollToActiveBlock;
    _ttsController.onChapterComplete = _handleAutoNextChapter;
    _ttsController.addListener(_handleTtsChanged);
    _lastVoiceSignature = _voiceSignature;
    widget.ttsSettingsStore?.addListener(_handleVoiceSettingsChanged);
    _initializeReader();
  }

  @override
  void dispose() {
    widget.ttsSettingsStore?.removeListener(_handleVoiceSettingsChanged);
    widget.globalAudioStore?.removeListener(_handleGlobalAudioChanged);
    _ttsController.removeListener(_handleTtsChanged);
    if (_ownsTtsController) {
      _ttsController.onChapterComplete = null;
      _ttsController.dispose();
    } else {
      _ttsController.onActiveBlockChanged = null;
    }
    _pageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleGlobalAudioChanged() {
    final gStore = widget.globalAudioStore;
    if (gStore == null || !mounted) return;
    if (gStore.activeBook?.id == widget.book.id &&
        gStore.activeChapterIndex != _chapterIndex) {
      final nextChapter = gStore.activeChapterIndex;
      final targetPage = _firstPageOfChapter(nextChapter);
      setState(() {
        _chapterIndex = nextChapter;
        _pageIndex = targetPage;
        _webPageIndex = 0;
        _webStartAtLastPage = false;
      });
      _saveCurrentPosition(nextChapter);
      if (_settings.layoutMode == ReaderLayoutMode.paged &&
          _pageController.hasClients) {
        _pageController.jumpToPage(targetPage);
      } else if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  Future<bool> _handleAutoNextChapter() async {
    final doc = _document;
    if (doc == null) return false;
    var next = _chapterIndex + 1;
    while (next < doc.chapters.length) {
      final hasReadable = doc.chapters[next].blocks.any(
        TtsController.isSpeakableBlock,
      );
      if (hasReadable) {
        _jumpToChapter(next);
        await _ttsController.playAt(0, fromCompletion: true);
        return true;
      }
      next++;
    }
    return false;
  }

  void _handlePointerDown(PointerDownEvent e) {
    _activePointers[e.pointer] = e.position;
    if (_activePointers.length == 2) {
      final pts = _activePointers.values.toList();
      _pinchStartDistance = (pts[0] - pts[1]).distance;
      _pinchStartFontSize = _settings.fontSize;
    }
  }

  void _handlePointerMove(PointerMoveEvent e) {
    if (!_activePointers.containsKey(e.pointer)) return;
    _activePointers[e.pointer] = e.position;
    if (_activePointers.length == 2 &&
        _pinchStartDistance != null &&
        _pinchStartDistance! > 24) {
      final pts = _activePointers.values.toList();
      final dist = (pts[0] - pts[1]).distance;
      final scale = dist / _pinchStartDistance!;
      final nextSize = (_pinchStartFontSize * scale).clamp(12.0, 34.0);
      if ((nextSize - _settings.fontSize).abs() >= 0.4) {
        _updateSettings(_settings.copyWith(fontSize: nextSize));
      }
    }
  }

  void _handlePointerUpOrCancel(PointerEvent e) {
    _activePointers.remove(e.pointer);
    if (_activePointers.length < 2) {
      _pinchStartDistance = null;
    }
  }

  void _handleVoiceSettingsChanged() {
    if (!_ownsTtsController) return;
    final store = widget.ttsSettingsStore;
    if (store == null) return;
    final sig = _voiceSignature;
    if (sig == _lastVoiceSignature) return;
    _lastVoiceSignature = sig;
    _ttsController.swapEngine(
      store.buildEngine(bookId: widget.book.id),
      voiceName: store.provider == TtsProviderType.device
          ? 'Giọng máy'
          : store.voiceId,
    );
    if (mounted) setState(() {});
  }

  void _openVoicePicker() {
    final store = widget.ttsSettingsStore;
    if (store == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mở sách từ Thư viện để đổi giọng đọc.')),
      );
      return;
    }
    showVoicePickerSheet(context, store: store);
  }

  void _handleTtsChanged() {
    if (mounted) setState(() {});
  }

  void _scrollToActiveBlock(String blockId) {
    if (_settings.layoutMode == ReaderLayoutMode.paged && _pages.isNotEmpty) {
      final target = _pages.indexWhere(
        (p) => p.blocks.any(
          (b) => b.id == blockId || b.canonicalId == blockId,
        ),
      );
      if (target >= 0 && target != _pageIndex && _pageController.hasClients) {
        _pageController.jumpToPage(target);
        _handlePageChanged(target);
        return;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _blockKeys[blockId];
      final ctx = key?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          alignment: 0.25,
        );
      }
    });
  }

  /// Chia các chương thành trang sách chuẩn Apple Books thông qua [EpubPaginator].
  List<BookPageSlice> _ensurePages(Size size) {
    final doc = _document;
    if (doc == null) return const [];
    final key =
        '${identityHashCode(doc)}|${size.width.round()}x${size.height.round()}|${_settings.fontSize}|${_settings.lineHeight}|${_settings.pageMargin}';
    if (key == _pagesKey && _pages.isNotEmpty) return _pages;

    final pages = EpubPaginator.paginate(
      document: doc,
      width: size.width,
      height: size.height,
      settings: _settings,
    );
    _pages = pages;
    _pagesKey = key;
    return pages;
  }

  int _firstPageOfChapter(int chapter) {
    final i = _pages.indexWhere((p) => p.chapterIndex == chapter);
    return i < 0 ? 0 : i;
  }

  void _handlePageChanged(int index) {
    if (index < 0 || index >= _pages.length) return;
    final page = _pages[index];
    final chapterChanged = page.chapterIndex != _chapterIndex;
    setState(() {
      _pageIndex = index;
      _chapterIndex = page.chapterIndex;
    });
    if (chapterChanged) {
      _syncChapterBlocks(page.chapterIndex);
      _saveCurrentPosition(page.chapterIndex);
    }
  }

  void _jumpToChapterPageAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pages.isEmpty) return;
      final target = _firstPageOfChapter(_chapterIndex);
      _pageIndex = target;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(target);
      }
      setState(() {});
    });
  }

  double get _footnotePopupFontSize =>
      (_settings.fontSize * 0.85).clamp(11.0, 28.0);

  /// Bấm vào số chú thích → pop-up kính mờ ngay tại chỗ, không nhảy trang.
  void _showFootnote(EpubBlock block, String footnoteId) {
    String? content;
    for (final f in block.footnotes) {
      if (f.id == footnoteId) content = f.content;
    }
    content ??= _document?.allFootnotes[footnoteId];
    if (content == null) {
      final frag = footnoteId.split('#').last;
      content = _document?.allFootnotes[frag];
    }
    if (content == null || content.isEmpty) return;
    showTransparentFootnote(
      context,
      content: content,
      fontFamily: _settings.fontFamily.fontName,
      fontSize: _footnotePopupFontSize,
    );
  }

  static String _cssHex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  GlobalKey _keyForBlock(String blockId) {
    return _blockKeys.putIfAbsent(blockId, () => GlobalKey());
  }

  EpubDocument _buildLocalFallbackDocument() {
    final isDefaultBible = widget.book.id == DefaultBibles.bdhd2010Id ||
        widget.book.id == DefaultBibles.nvb2002Id;
    final paragraphs = widget.book.sampleParagraphs
        .where((p) => p.trim().isNotEmpty)
        .toList();
    final bibleToc = isDefaultBible
        ? <EpubTocEntry>[
            const EpubTocEntry(
              title: 'Cựu Ước (39 sách)',
              chapterIndex: 0,
              level: 0,
            ),
            for (final b in BibleReferenceTtsNormalizer.all66Books
                .where((x) => !x.isNewTestament))
              EpubTocEntry(title: b.canonical, chapterIndex: 0, level: 1),
            const EpubTocEntry(
              title: 'Tân Ước (27 sách)',
              chapterIndex: 0,
              level: 0,
            ),
            for (final b in BibleReferenceTtsNormalizer.all66Books
                .where((x) => x.isNewTestament))
              EpubTocEntry(title: b.canonical, chapterIndex: 0, level: 1),
          ]
        : const <EpubTocEntry>[];
    return EpubDocument(
      title: widget.book.title,
      author: widget.book.author,
      coverImageBytes: widget.book.coverImageBytes,
      tocEntries: bibleToc,
      chapters: [
        EpubChapter(
          index: 0,
          title: widget.book.title,
          href: 'local',
          rawHtml: isDefaultBible
              ? DefaultBibles.buildIndexHtml(widget.book)
              : null,
          blocks: [
            EpubBlock(
              id: 'ch0_title',
              type: EpubBlockType.heading,
              runs: [InlineSpanRun(text: widget.book.title)],
            ),
            if (paragraphs.isEmpty)
              const EpubBlock(
                id: 'ch0_empty',
                type: EpubBlockType.paragraph,
                runs: [
                  InlineSpanRun(
                    text:
                        'Chưa tìm thấy nội dung văn bản hiển thị trong tệp sách này.',
                  ),
                ],
              )
            else
              for (var i = 0; i < paragraphs.length; i++)
                EpubBlock(
                  id: 'ch0_b$i',
                  type: (isDefaultBible && i == paragraphs.length - 1)
                      ? EpubBlockType.bibliography
                      : EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: paragraphs[i])],
                ),
          ],
        ),
      ],
    );
  }

  Future<void> _initializeReader() async {
    try {
      final Future<EpubDocument> docFuture;
      if (widget.book.epubBytes != null) {
        docFuture = () async {
          final parsed = await EpubParser.parseBytesAsync(
            widget.book.epubBytes!,
            cacheKey: widget.book.id,
          );
          if (parsed.chapters.isEmpty ||
              parsed.chapters.every((c) => c.blocks.isEmpty)) {
            return _buildLocalFallbackDocument();
          }
          return parsed;
        }();
      } else if (widget.book.epubAssetPath != null) {
        docFuture = EpubParser.loadFromAsset(widget.book.epubAssetPath!);
      } else {
        docFuture = Future.value(_buildLocalFallbackDocument());
      }

      final results = await Future.wait([
        docFuture,
        ReaderStorage.loadSettings(),
        ReaderStorage.loadPosition(widget.book.id),
        ReaderStorage.loadBookmarks(widget.book.id),
        ReaderStorage.loadHighlights(widget.book.id),
      ]);

      final rawDoc = results[0] as EpubDocument;
      final doc = rawDoc.chapters.isEmpty
          ? _buildLocalFallbackDocument()
          : rawDoc;
      final settings = results[1] as ReaderSettings;
      final savedPos = results[2] as ReadingPosition?;
      final bookmarks = results[3] as List<ReaderBookmark>;
      final highlights = results[4] as Map<String, ReaderHighlight>;

      final requested =
          widget.initialChapterIndex ?? savedPos?.chapterIndex ?? 0;
      final maxIndex = doc.chapters.length - 1;
      final initialChapter = maxIndex <= 0 ? 0 : requested.clamp(0, maxIndex);

      final hasImportedOriginal = OriginalDocumentView.isSupported &&
          ((widget.book.originalHtml?.isNotEmpty ?? false) ||
              (doc.chapters.isNotEmpty &&
                  (doc.chapters[initialChapter].rawHtml?.isNotEmpty ?? false)));

      if (!mounted) return;
      final gStore = widget.globalAudioStore;
      if (gStore != null && doc.chapters.isNotEmpty) {
        final old = _ttsController;
        final attached = gStore.attachSession(
          book: widget.book,
          document: doc,
          chapterIndex: initialChapter,
          overrideEngine: widget.ttsEngine,
          overrideVoiceName: widget.voiceName,
        );
        if (!identical(attached, old)) {
          old.removeListener(_handleTtsChanged);
          old.onActiveBlockChanged = null;
          old.onChapterComplete = null;
          if (_ownsTtsController) old.dispose();
          _ttsController = attached;
          _ownsTtsController = false;
          _ttsController.onActiveBlockChanged = _scrollToActiveBlock;
          _ttsController.addListener(_handleTtsChanged);
          gStore.addListener(_handleGlobalAudioChanged);
        }
      } else if (doc.chapters.isNotEmpty) {
        _ttsController.setChapterBlocks(doc.chapters[initialChapter].blocks);
        _ttsController.updateMetadata(
          chapterTitle: doc.chapters[initialChapter].title,
        );
      }

      setState(() {
        _document = doc;
        _settings = settings;
        _chapterIndex = initialChapter;
        _bookmarks = bookmarks;
        _highlights = highlights;
        _useOriginalDesign = hasImportedOriginal;
        _loading = false;
      });

      if (settings.layoutMode == ReaderLayoutMode.paged) {
        _jumpToChapterPageAfterLayout();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể mở sách: $e';
        _loading = false;
      });
    }
  }

  bool get _isCurrentChapterBookmarked =>
      _bookmarks.any((bm) => bm.chapterIndex == _chapterIndex);

  double get _overallProgress {
    final doc = _document;
    if (doc == null || doc.chapters.isEmpty) return 0;
    final showOriginal = _useOriginalDesign && _activeOriginalHtml != null;
    if (showOriginal &&
        _settings.layoutMode == ReaderLayoutMode.paged &&
        _webTotalPages > 1) {
      return ((_webPageIndex + 1) / _webTotalPages).clamp(0.0, 1.0);
    }
    if (!showOriginal &&
        _settings.layoutMode == ReaderLayoutMode.paged &&
        _pages.isNotEmpty) {
      return ((_pageIndex + 1) / _pages.length).clamp(0.0, 1.0);
    }
    return ((_chapterIndex + 1) / doc.chapters.length).clamp(0.0, 1.0);
  }

  Future<void> _saveCurrentPosition(int chapterIndex, {int blockIndex = 0}) {
    final doc = _document;
    final total = (doc == null || doc.chapters.isEmpty)
        ? 1
        : doc.chapters.length;
    final prog = (chapterIndex + 1) / total;
    widget.libraryStore?.updateReadingProgress(
      widget.book.id,
      currentChapter: chapterIndex + 1,
      progress: prog,
    );
    return ReaderStorage.savePosition(
      widget.book.id,
      ReadingPosition(
        chapterIndex: chapterIndex,
        blockIndex: blockIndex,
        progress: prog,
      ),
    );
  }

  void _syncChapterBlocks(int index) {
    final doc = _document;
    if (doc == null || index < 0 || index >= doc.chapters.length) return;
    if (!_ownsTtsController && widget.globalAudioStore != null) {
      widget.globalAudioStore!.updateActiveChapter(index);
    } else {
      final wasPlaying = _ttsController.isPlaying;
      _ttsController.setChapterBlocks(
        doc.chapters[index].blocks,
        resetIndex: true,
      );
      _ttsController.updateMetadata(chapterTitle: doc.chapters[index].title);
      if (wasPlaying) {
        _ttsController.playAt(0);
      }
    }
  }

  void _saveAudioBookmark() {
    final doc = _document;
    if (doc == null || doc.chapters.isEmpty) return;
    final chapter = doc.chapters[_chapterIndex];
    final excerpt = _ttsController.activeBlockText.trim();
    final shortExcerpt = excerpt.isEmpty
        ? chapter.title
        : (excerpt.length > 48 ? '${excerpt.substring(0, 48)}…' : excerpt);
    final label = '🎧 ${chapter.title}: “$shortExcerpt”';
    setState(() {
      _bookmarks.add(
        ReaderBookmark(
          chapterIndex: _chapterIndex,
          chapterTitle: label,
          createdAtIso: DateTime.now().toIso8601String(),
        ),
      );
    });
    ReaderStorage.saveBookmarks(widget.book.id, _bookmarks);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã lưu khoảnh khắc đang nghe vào Đánh dấu.')),
    );
  }

  void _jumpToChapter(int index, {bool startAtLastPage = false}) {
    final doc = _document;
    if (doc == null || index < 0 || index >= doc.chapters.length) return;
    final targetPage = _firstPageOfChapter(index);
    setState(() {
      _chapterIndex = index;
      _pageIndex = targetPage;
      _webPageIndex = 0;
      _webStartAtLastPage = startAtLastPage;
    });
    _syncChapterBlocks(index);
    _saveCurrentPosition(index);

    if (_settings.layoutMode == ReaderLayoutMode.paged &&
        _pageController.hasClients) {
      _pageController.animateToPage(
        targetPage,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleBookmark() {
    final doc = _document;
    if (doc == null || doc.chapters.isEmpty) return;
    final chapter = doc.chapters[_chapterIndex];
    setState(() {
      if (_isCurrentChapterBookmarked) {
        _bookmarks.removeWhere((b) => b.chapterIndex == _chapterIndex);
      } else {
        _bookmarks.add(
          ReaderBookmark(
            chapterIndex: _chapterIndex,
            chapterTitle: chapter.title,
            createdAtIso: DateTime.now().toIso8601String(),
          ),
        );
      }
    });
    ReaderStorage.saveBookmarks(widget.book.id, _bookmarks);
  }

  void _updateSettings(ReaderSettings next) {
    final switchedToPaged =
        next.layoutMode == ReaderLayoutMode.paged &&
        _settings.layoutMode != ReaderLayoutMode.paged;
    setState(() {
      _settings = next;
      if (switchedToPaged) {
        _webPageIndex = 0;
        _webStartAtLastPage = false;
      }
    });
    ReaderStorage.saveSettings(next);

    if (switchedToPaged && !_useOriginalDesign) {
      _jumpToChapterPageAfterLayout();
    }
  }

  void _setLayoutModeFromBar(ReaderLayoutMode mode) {
    _updateSettings(_settings.copyWith(layoutMode: mode));
  }

  void _openSettingsSheet() {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) => ReaderSettingsSheet(
          settings: _settings,
          currentThemeMode: widget.currentThemeMode,
          onSettingsChanged: (next) {
            _updateSettings(next);
            setModalState(() {});
          },
          onThemeModeChanged: (mode) {
            widget.onThemeModeChanged(mode);
            setModalState(() {});
          },
        ),
      ),
    );
  }

  void _openTocSheet() {
    final doc = _document;
    if (doc == null) return;
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => ReaderTocSheet(
        document: doc,
        currentChapterIndex: _chapterIndex,
        bookmarks: _bookmarks,
        highlights: _highlights.values.toList(),
        onJumpToChapter: _jumpToChapter,
      ),
    );
  }

  void _openTargetBook(Book targetBook, int chapterIndex) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          book: targetBook,
          initialChapterIndex: chapterIndex,
          currentThemeMode: widget.currentThemeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          communityStore: widget.communityStore,
          libraryStore: widget.libraryStore,
          voiceName: widget.ttsSettingsStore?.voiceId ?? widget.voiceName,
          ttsSettingsStore: widget.ttsSettingsStore,
          globalAudioStore: widget.globalAudioStore,
          onQuoteSentToGroup: widget.onQuoteSentToGroup,
        ),
      ),
    );
  }

  void _openCrossReference(CrossReference reference) {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => CrossReferenceSheet(
        reference: reference,
        allBooks: _allLibraryBooks,
        onOpenBook: _openTargetBook,
      ),
    );
  }

  void _openCrossLibrarySearch(String phrase) {
    final clean = phrase.trim();
    if (clean.isEmpty) return;
    final palette = context.palette;
    final allBooks = _allLibraryBooks;
    final currentBookResults = _document == null
        ? const <CrossReference>[]
        : CrossLibrarySearch.searchCurrentDocument(
            phrase: clean,
            document: _document!,
            bookId: widget.book.id,
            bookTitle: widget.book.title,
          );
    final libraryResults = CrossLibrarySearch.searchLibrary(
      phrase: clean,
      libraryBooks: allBooks,
      excludeBookId: widget.book.id,
    );
    final webLinks = CrossLibrarySearch.buildWebLinks(clean);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => CrossLibraryResultsSheet(
        phrase: clean,
        currentBookResults: currentBookResults,
        libraryResults: libraryResults,
        webLinks: webLinks,
        allBooks: allBooks,
        onJumpToCurrentChapter: _jumpToChapter,
        onOpenBook: _openTargetBook,
      ),
    );
  }

  void _openQuoteShareSheet(String quote) {
    final clean = quote.trim();
    if (clean.isEmpty) return;
    final palette = context.palette;
    final chapterTitle =
        _document?.chapters[_chapterIndex].title ?? 'Chương ${_chapterIndex + 1}';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => QuoteShareSheet(
        quote: clean,
        bookTitle: widget.book.title,
        author: widget.book.author,
        chapterTitle: chapterTitle,
        fontFamily: _settings.fontFamily.fontName,
        communityStore: widget.communityStore,
        onQuoteSentToGroup: widget.onQuoteSentToGroup,
      ),
    );
  }

  void _openHighlightSheet(
    EpubBlock block, {
    String? selectedText,
    int? startOffset,
    int? endOffset,
  }) {
    final palette = context.palette;
    final existing = _highlights[block.id];
    var selectedColor = existing?.color ?? HighlightColor.yellow;
    final noteController = TextEditingController(text: existing?.note ?? '');
    final phraseText = (selectedText != null && selectedText.trim().isNotEmpty)
        ? selectedText.trim()
        : existing?.selectedText;
    final effStart = startOffset ?? existing?.startOffset;
    final effEnd = endOffset ?? existing?.endOffset;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tô sáng & Ghi chú nhanh',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                block.plainText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: HighlightColor.values.map((color) {
                  final active = color == selectedColor;
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: InkWell(
                      borderRadius: AppSpacing.pillRadius,
                      onTap: () => setModalState(() => selectedColor = color),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color.swatch,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active
                                ? palette.textPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: active
                            ? const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: Colors.black87,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Viết ghi chú suy ngẫm của bạn...',
                  filled: true,
                  fillColor: palette.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(color: palette.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(color: palette.border),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (existing != null)
                    TextButton(
                      onPressed: () {
                        setState(() => _highlights.remove(block.id));
                        ReaderStorage.saveHighlights(
                          widget.book.id,
                          _highlights,
                        );
                        Navigator.pop(context);
                      },
                      child: const Text('Xóa'),
                    ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                    ),
                    onPressed: () {
                      final updated = ReaderHighlight(
                        blockId: block.id,
                        chapterIndex: _chapterIndex,
                        excerpt: phraseText ?? block.plainText,
                        color: selectedColor,
                        note: noteController.text.trim(),
                        selectedText: phraseText,
                        startOffset: effStart,
                        endOffset: effEnd,
                      );
                      setState(() => _highlights[block.id] = updated);
                      ReaderStorage.saveHighlights(widget.book.id, _highlights);
                      Navigator.pop(context);
                    },
                    child: const Text('Lưu lại'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(context);
                    _ttsController.playBlockById(
                      block.id,
                      charOffset: effStart ?? 0,
                    );
                  },
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                  label: Text(
                    effStart != null && effStart > 0
                        ? 'Nghe từ cụm chữ đã chọn'
                        : 'Nghe từ đoạn này',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _openCrossLibrarySearch(phraseText ?? block.plainText);
                  },
                  icon: const Icon(Icons.auto_stories_outlined, size: 18),
                  label: const Text('Tham chiếu chéo toàn thư viện & Internet'),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _openQuoteShareSheet(phraseText ?? block.plainText);
                  },
                  icon: const Icon(Icons.format_quote_rounded, size: 18),
                  label: const Text('Tạo trích dẫn (Nhóm / MXH / Obsidian)'),
                ),
              ),
              if (widget.communityStore != null) ...[
                const SizedBox(height: AppSpacing.xs),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _openSendToGroupSheet(
                        block,
                        initialComment: noteController.text.trim(),
                      );
                    },
                    icon: const Icon(Icons.groups_outlined, size: 18),
                    label: const Text('Đưa vào thảo luận nhóm'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openSendToGroupSheet(EpubBlock block, {String initialComment = ''}) {
    final store = widget.communityStore;
    if (store == null || store.visibleGroups.isEmpty) return;

    final palette = context.palette;
    final commentController = TextEditingController(text: initialComment);
    var selectedGroupId = store.selectedGroupId;
    final chapterTitle =
        _document?.chapters[_chapterIndex].title ?? 'Chương ${_chapterIndex + 1}';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Đưa vào thảo luận nhóm',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(8),
                  ),
                  border: Border(
                    left: BorderSide(color: palette.gold, width: 3),
                  ),
                ),
                child: Text(
                  '“${block.plainText}”',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: selectedGroupId,
                decoration: InputDecoration(
                  labelText: 'Chọn nhóm nhỏ',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                items: store.visibleGroups
                    .map(
                      (g) => DropdownMenuItem(value: g.id, child: Text(g.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setModalState(() => selectedGroupId = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: commentController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Thêm cảm nhận hoặc câu hỏi thảo luận...',
                  filled: true,
                  fillColor: palette.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentOnColor,
                  ),
                  onPressed: () {
                    final note = commentController.text.trim();
                    store.addDiscussion(
                      groupId: selectedGroupId,
                      content: note.isEmpty
                          ? 'Mình muốn cùng cả nhóm suy ngẫm đoạn sách này.'
                          : note,
                      bookExcerpt: block.plainText,
                      bookSourceLabel: '${widget.book.title} · $chapterTitle',
                    );
                    Navigator.pop(context);
                    Navigator.pop(this.context);
                    widget.onQuoteSentToGroup?.call();
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã đưa đoạn trích vào phòng thảo luận nhóm.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Gửi sang nhóm nhỏ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? get _activeOriginalHtml {
    final doc = _document;
    if (doc != null && doc.chapters.isNotEmpty) {
      final chHtml = doc.chapters[_chapterIndex].rawHtml;
      if (chHtml != null && chHtml.trim().isNotEmpty) {
        return chHtml;
      }
    }
    final bookHtml = widget.book.originalHtml;
    if (bookHtml != null && bookHtml.trim().isNotEmpty) return bookHtml;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenSize = MediaQuery.sizeOf(context);
    final horizontalPad = _settings.horizontalPaddingFor(screenSize.width);
    final dimOpacity = ((1.0 - _settings.brightness) * 0.65).clamp(0.0, 0.55);
    final originalHtml = _activeOriginalHtml;
    final showOriginal = _useOriginalDesign && originalHtml != null;
    final isPagedLayout = _settings.layoutMode == ReaderLayoutMode.paged;
    final isPagedActive = !showOriginal && isPagedLayout;
    final pages = isPagedActive
        ? _ensurePages(screenSize)
        : const <BookPageSlice>[];
    final currentTitle = (_document != null && _document!.chapters.isNotEmpty)
        ? _document!.chapters[_chapterIndex].title
        : widget.book.title;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          else if (showOriginal)
            OriginalDocumentView(
              html: originalHtml,
              topPadding: MediaQuery.paddingOf(context).top + 64,
              bottomPadding: _ttsController.isVisible ? 205 : 132,
              horizontalPadding: horizontalPad,
              fontSize: _settings.fontSize,
              lineHeight: _settings.lineHeight,
              textAlignCss: _settings.textAlign.cssValue,
              backgroundColorCss: _cssHex(palette.background),
              textColorCss: _cssHex(palette.textPrimary),
              accentColorCss: _cssHex(palette.accent),
              isDark: widget.currentThemeMode == ReadingThemeMode.dark,
              isPaged: isPagedLayout,
              startAtLastPage: _webStartAtLastPage,
              isListeningMode: _ttsController.isVisible,
              activeBlockText: _ttsController.isVisible
                  ? _ttsController.activeBlockText
                  : null,
              activeWordRange: _ttsController.isVisible
                  ? _ttsController.activeWordRange
                  : null,
              footnotes: _document?.allFootnotes ?? const {},
              onFootnoteTap: (marker, content) => showTransparentFootnote(
                context,
                content: content,
                fontFamily: _settings.fontFamily.fontName,
                fontSize: _footnotePopupFontSize,
              ),
              onCrossRefRequested: _openCrossLibrarySearch,
              onQuoteRequested: _openQuoteShareSheet,
              onRequestNextChapter: () {
                final doc = _document;
                if (doc != null && _chapterIndex + 1 < doc.chapters.length) {
                  _jumpToChapter(_chapterIndex + 1);
                }
              },
              onRequestPrevChapter: () {
                if (_chapterIndex > 0) {
                  _jumpToChapter(_chapterIndex - 1, startAtLastPage: true);
                }
              },
              onPageChanged: (page, total) {
                if (mounted &&
                    (page != _webPageIndex || total != _webTotalPages)) {
                  setState(() {
                    _webPageIndex = page;
                    _webTotalPages = total;
                  });
                }
              },
              onSpeakAtRequested: (text, charOffset) async {
                final ok = await _ttsController.playMatchingText(
                  text,
                  charOffset: charOffset,
                );
                if (!ok) {
                  await _ttsController.openAndTogglePlay();
                }
              },
              onFontSizePinched: (newSize) => _updateSettings(
                _settings.copyWith(fontSize: newSize.clamp(12.0, 34.0)),
              ),
              onTapToggleChrome: () =>
                  setState(() => _showChrome = !_showChrome),
            )
          else if (_document != null && _document!.chapters.isNotEmpty)
            Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: _handlePointerDown,
              onPointerMove: _handlePointerMove,
              onPointerUp: _handlePointerUpOrCancel,
              onPointerCancel: _handlePointerUpOrCancel,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _showChrome = !_showChrome),
                child: isPagedActive && pages.isNotEmpty
                    ? BookPageTurnView(
                        controller: _pageController,
                        itemCount: pages.length,
                        contentSignature: Object.hash(
                          _settings,
                          widget.currentThemeMode,
                          _highlights.length,
                          _ttsController.isVisible
                              ? _ttsController.activeBlockId
                              : null,
                          _ttsController.isVisible
                              ? _ttsController.activeWordRange
                              : null,
                        ),
                        onTapCenter: () =>
                            setState(() => _showChrome = !_showChrome),
                        onPageChanged: _handlePageChanged,
                        itemBuilder: (context, index) {
                          final bookPage = pages[index];
                          final baseChapter =
                              _document!.chapters[bookPage.chapterIndex];
                          final pageChapter = EpubChapter(
                            index: baseChapter.index,
                            title: baseChapter.title,
                            href: baseChapter.href,
                            blocks: bookPage.blocks,
                          );
                          return _ChapterContentView(
                            chapter: pageChapter,
                            settings: _settings,
                            horizontalPadding: horizontalPad,
                            highlights: _highlights,
                            activeTtsBlockId: _ttsController.activeBlockId,
                            activeWordRange: _ttsController.activeWordRange,
                            keyForBlock: _keyForBlock,
                            onBlockTap: (block) {
                              if (_ttsController.isVisible) {
                                _ttsController.playBlockById(
                                  block.canonicalId,
                                  charOffset: block.sourceCharOffset,
                                );
                              } else {
                                _openHighlightSheet(block);
                              }
                            },
                            onSpeakFromOffset: (block, offset) =>
                                _ttsController.playBlockById(
                                  block.canonicalId,
                                  charOffset: block.sourceCharOffset + offset,
                                ),
                            onFootnoteTap: _showFootnote,
                            onPhraseHighlight: (block, text, start, end) =>
                                _openHighlightSheet(
                                  block,
                                  selectedText: text,
                                  startOffset: block.sourceCharOffset + start,
                                  endOffset: block.sourceCharOffset + end,
                                ),
                            onPhraseCrossRef: _openCrossLibrarySearch,
                            onPhraseQuote: _openQuoteShareSheet,
                            onCrossRefTap: _openCrossReference,
                            bottomPadding: _ttsController.isVisible ? 205 : 135,
                            footer: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Center(
                                child: Text(
                                  'Trang ${bookPage.pageInChapter + 1}/${bookPage.pagesInChapter} · ${baseChapter.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: palette.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : _ChapterContentView(
                        scrollController: _scrollController,
                        chapter: _document!.chapters[_chapterIndex],
                        settings: _settings,
                        horizontalPadding: horizontalPad,
                        highlights: _highlights,
                        activeTtsBlockId: _ttsController.activeBlockId,
                        activeWordRange: _ttsController.activeWordRange,
                        keyForBlock: _keyForBlock,
                        onBlockTap: (block) {
                          if (_ttsController.isVisible) {
                            _ttsController.playBlockById(block.id);
                          } else {
                            _openHighlightSheet(block);
                          }
                        },
                        onSpeakFromOffset: (block, offset) => _ttsController
                            .playBlockById(block.id, charOffset: offset),
                        onFootnoteTap: _showFootnote,
                        onPhraseHighlight: (block, text, start, end) =>
                            _openHighlightSheet(
                              block,
                              selectedText: text,
                              startOffset: start,
                              endOffset: end,
                            ),
                        onPhraseCrossRef: _openCrossLibrarySearch,
                        onPhraseQuote: _openQuoteShareSheet,
                        onCrossRefTap: _openCrossReference,
                        bottomPadding: _ttsController.isVisible ? 205 : 135,
                        footer: _ChapterFooterNav(
                          hasPrev: _chapterIndex > 0,
                          hasNext:
                              _chapterIndex < _document!.chapters.length - 1,
                          onPrev: () => _jumpToChapter(_chapterIndex - 1),
                          onNext: () => _jumpToChapter(_chapterIndex + 1),
                        ),
                      ),
              ),
            ),

          // Thanh công cụ trên cùng
          if (!_loading && _document != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              top: _showChrome ? 0 : -110,
              left: 0,
              right: 0,
              child: Container(
                color: palette.background.withValues(alpha: 0.96),
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: palette.border)),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Quay lại',
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            currentTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                          ),
                        ),
                        if (originalHtml != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: InkWell(
                              borderRadius: AppSpacing.pillRadius,
                              onTap: () => setState(
                                () => _useOriginalDesign = !_useOriginalDesign,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: showOriginal
                                      ? palette.accent
                                      : palette.accentSoft,
                                  borderRadius: AppSpacing.pillRadius,
                                ),
                                child: Text(
                                  showOriginal ? 'Gốc' : 'Êm',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: showOriginal
                                        ? palette.accentOnColor
                                        : palette.accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Nghe sách tiếng Việt',
                          icon: Icon(
                            _ttsController.isVisible
                                ? Icons.headphones_rounded
                                : Icons.headphones_outlined,
                            color: _ttsController.isVisible
                                ? palette.accent
                                : palette.textPrimary,
                            size: 21,
                          ),
                          onPressed: () => _ttsController.openAndTogglePlay(),
                        ),
                        IconButton(
                          tooltip: 'Mục lục & Ghi chú',
                          icon: const Icon(Icons.list_rounded, size: 22),
                          onPressed: _openTocSheet,
                        ),
                        IconButton(
                          tooltip: 'Đánh dấu trang',
                          icon: Icon(
                            _isCurrentChapterBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: _isCurrentChapterBookmarked
                                ? palette.gold
                                : palette.textPrimary,
                            size: 20,
                          ),
                          onPressed: _toggleBookmark,
                        ),
                        TextButton(
                          onPressed: _openSettingsSheet,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(38, 38),
                            padding: EdgeInsets.zero,
                          ),
                          child: Text(
                            'Aa',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Thanh điều khiển nghe audio + thanh tác vụ dưới cùng
          if (!_loading && _document != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_ttsController.isVisible)
                    TtsPlayerBar(
                      controller: _ttsController,
                      voiceLabel: _voiceLabel,
                      onVoiceTap: _openVoicePicker,
                      onBookmarkTap: _saveAudioBookmark,
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: _showChrome ? null : 0,
                    child: _showChrome
                        ? Container(
                            color: palette.background.withValues(alpha: 0.96),
                            child: SafeArea(
                              top: false,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  8,
                                  AppSpacing.md,
                                  8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: palette.border),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Hàng 1: Tiêu đề đồng bộ 100% với thanh trên + phần trăm tiến độ
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            showOriginal && isPagedLayout
                                                ? '$currentTitle · Trang ${(_webPageIndex + 1).clamp(1, _webTotalPages)}/$_webTotalPages'
                                                : (isPagedActive &&
                                                        pages.isNotEmpty
                                                    ? '$currentTitle · Trang ${(_pageIndex + 1).clamp(1, pages.length)}/${pages.length}'
                                                    : '$currentTitle · (${_document!.chapters.isEmpty ? 0 : _chapterIndex + 1}/${_document!.chapters.length})'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: palette.textPrimary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${(_overallProgress * 100).round()}%',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.accent,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                    if (_document!.chapters.length > 1)
                                      SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3,
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                overlayRadius: 12,
                                              ),
                                        ),
                                        child: Slider(
                                          value: _chapterIndex.toDouble(),
                                          min: 0,
                                          max: (_document!.chapters.length - 1)
                                              .toDouble(),
                                          divisions:
                                              _document!.chapters.length - 1,
                                          onChanged: (value) =>
                                              _jumpToChapter(value.round()),
                                        ),
                                      ),
                                    const SizedBox(height: 4),
                                    // Hàng 2: Tuỳ chọn Giọng đọc Miền Nam + Chuyển đổi Cuộn dọc / Lật trang rõ ràng
                                    Row(
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            borderRadius: AppSpacing.pillRadius,
                                            onTap: _openVoicePicker,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: palette.surface,
                                                borderRadius:
                                                    AppSpacing.pillRadius,
                                                border: Border.all(
                                                  color: palette.border,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .record_voice_over_rounded,
                                                    size: 15,
                                                    color: palette.accent,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      _voiceLabel,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            palette.textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  Icon(
                                                    Icons
                                                        .arrow_drop_down_rounded,
                                                    size: 18,
                                                    color: palette.accent,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: palette.surface,
                                            borderRadius: AppSpacing.pillRadius,
                                            border: Border.all(
                                              color: palette.border,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              _BottomLayoutModeChip(
                                                icon: Icons.swap_vert_rounded,
                                                label: 'Cuộn',
                                                selected: !isPagedLayout,
                                                palette: palette,
                                                onTap: () =>
                                                    _setLayoutModeFromBar(
                                                      ReaderLayoutMode.scroll,
                                                    ),
                                              ),
                                              _BottomLayoutModeChip(
                                                icon:
                                                    Icons.auto_stories_rounded,
                                                label: 'Lật trang',
                                                selected: isPagedLayout,
                                                palette: palette,
                                                onTap: () =>
                                                    _setLayoutModeFromBar(
                                                      ReaderLayoutMode.paged,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

          if (dimOpacity > 0.01)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: dimOpacity),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BottomLayoutModeChip extends StatelessWidget {
  const _BottomLayoutModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppSpacing.pillRadius,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? palette.accent : Colors.transparent,
          borderRadius: AppSpacing.pillRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? palette.accentOnColor : palette.textPrimary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? palette.accentOnColor : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterContentView extends StatelessWidget {
  const _ChapterContentView({
    required this.chapter,
    required this.settings,
    required this.highlights,
    required this.activeTtsBlockId,
    required this.keyForBlock,
    required this.onBlockTap,
    required this.onCrossRefTap,
    this.horizontalPadding = 24,
    this.activeWordRange,
    this.onFootnoteTap,
    this.onPhraseHighlight,
    this.onPhraseCrossRef,
    this.onPhraseQuote,
    this.onSpeakFromOffset,
    this.scrollController,
    this.footer,
    this.bottomPadding = 115,
  });

  final EpubChapter chapter;
  final ReaderSettings settings;
  final double horizontalPadding;
  final Map<String, ReaderHighlight> highlights;
  final String? activeTtsBlockId;
  final (int start, int end)? activeWordRange;
  final GlobalKey Function(String blockId) keyForBlock;
  final ValueChanged<EpubBlock> onBlockTap;
  final void Function(EpubBlock block, String footnoteId)? onFootnoteTap;
  final void Function(EpubBlock block, String text, int start, int end)?
  onPhraseHighlight;
  final ValueChanged<String>? onPhraseCrossRef;
  final ValueChanged<String>? onPhraseQuote;
  final void Function(EpubBlock block, int charOffset)? onSpeakFromOffset;
  final ValueChanged<CrossReference> onCrossRefTap;
  final ScrollController? scrollController;
  final Widget? footer;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        86,
        horizontalPadding,
        bottomPadding,
      ),
      children: [
        if (chapter.blocks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: 40,
                  color: palette.textSecondary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Chương này chưa có nội dung hiển thị.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < chapter.blocks.length; i++) ...[
            _buildBlock(
              context,
              palette,
              chapter.blocks[i],
              prevBlockType:
                  chapter.blocks[i].prevBlockTypeOverride ??
                  (i > 0 ? chapter.blocks[i - 1].type : null),
            ),
            const SizedBox(height: 16),
          ],
        ?footer,
      ],
    );
  }

  /// Tách các `InlineSpanRun` theo biên ký tự để tô sáng chính xác:
  /// 1) Cụm từ đã được người dùng bôi đen highlight
  /// 2) Từ đang được giọng đọc TTS đọc tới (karaoke word highlight)
  /// 3) Số chú thích bấm trực tiếp để mở pop-up kính mờ ngay tại chỗ
  List<TextSpan> _buildLayeredSpans({
    required EpubBlock block,
    required AppPalette palette,
    required ReaderHighlight? highlight,
    required (int start, int end)? spokenWord,
  }) {
    final fullText = block.runs.map((r) => r.text).join();
    if (fullText.isEmpty) return const [];

    final boldFlags = List<bool>.filled(fullText.length, false);
    final italicFlags = List<bool>.filled(fullText.length, false);
    final footnoteIds = List<String?>.filled(fullText.length, null);
    var cursor = 0;
    for (final run in block.runs) {
      for (var i = 0; i < run.text.length && cursor < fullText.length; i++) {
        boldFlags[cursor] = run.isBold;
        italicFlags[cursor] = run.isItalic;
        footnoteIds[cursor] = run.footnoteId;
        cursor++;
      }
    }

    int? hlStart;
    int? hlEnd;
    if (highlight != null && highlight.isPhraseHighlight) {
      if (highlight.startOffset != null &&
          highlight.endOffset != null &&
          highlight.endOffset! > highlight.startOffset!) {
        hlStart = highlight.startOffset!.clamp(0, fullText.length);
        hlEnd = highlight.endOffset!.clamp(hlStart, fullText.length);
      } else if (highlight.selectedText != null &&
          highlight.selectedText!.trim().isNotEmpty) {
        final idx = fullText.toLowerCase().indexOf(
          highlight.selectedText!.trim().toLowerCase(),
        );
        if (idx >= 0) {
          hlStart = idx;
          hlEnd = (idx + highlight.selectedText!.trim().length).clamp(
            idx,
            fullText.length,
          );
        }
      }
    }

    final wStart = spokenWord != null
        ? spokenWord.$1.clamp(0, fullText.length)
        : -1;
    final wEnd = spokenWord != null
        ? spokenWord.$2.clamp(wStart, fullText.length)
        : -1;

    final boundaries = <int>{0, fullText.length};
    for (var i = 1; i < fullText.length; i++) {
      if (boldFlags[i] != boldFlags[i - 1] ||
          italicFlags[i] != italicFlags[i - 1] ||
          footnoteIds[i] != footnoteIds[i - 1]) {
        boundaries.add(i);
      }
    }
    if (hlStart != null && hlEnd != null) {
      boundaries.add(hlStart);
      boundaries.add(hlEnd);
    }
    if (wStart >= 0 && wEnd > wStart) {
      boundaries.add(wStart);
      boundaries.add(wEnd);
    }

    final sorted = boundaries.toList()..sort();
    final spans = <TextSpan>[];
    for (var i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (b <= a) continue;
      final inPhraseHl =
          hlStart != null && hlEnd != null && a >= hlStart && b <= hlEnd;
      final inSpokenWord =
          wStart >= 0 && wEnd > wStart && a >= wStart && b <= wEnd;
      final fnId = footnoteIds[a];

      spans.add(
        TextSpan(
          text: fullText.substring(a, b),
          recognizer: (fnId != null && onFootnoteTap != null)
              ? (TapGestureRecognizer()
                  ..onTap = () => onFootnoteTap!(block, fnId))
              : null,
          style: TextStyle(
            color: inSpokenWord
                ? const Color(0xFF111110)
                : (fnId != null ? palette.accent : null),
            fontSize: fnId != null
                ? (settings.fontSize - 2.5).clamp(11.5, 18.0)
                : null,
            fontWeight: (boldFlags[a] || inSpokenWord || fnId != null)
                ? FontWeight.w700
                : FontWeight.w400,
            fontStyle: italicFlags[a] ? FontStyle.italic : FontStyle.normal,
            backgroundColor: inSpokenWord
                ? const Color(0xFFF5C542)
                : (fnId != null
                      ? palette.accentSoft
                      : (inPhraseHl ? highlight!.color.background : null)),
            decoration: inSpokenWord ? TextDecoration.underline : null,
            decorationColor: inSpokenWord ? palette.accent : null,
          ),
        ),
      );
    }
    return spans;
  }

  Widget _buildSelectableText({
    required BuildContext context,
    required AppPalette palette,
    required EpubBlock block,
    required TextStyle baseStyle,
    required TextAlign textAlign,
    required ReaderHighlight? highlight,
    required (int start, int end)? spokenWord,
    bool firstLineIndent = false,
  }) {
    final fullText = block.runs.map((r) => r.text).join();
    final spans = _buildLayeredSpans(
      block: block,
      palette: palette,
      highlight: highlight,
      spokenWord: spokenWord,
    );
    final indentOffset = firstLineIndent ? 1 : 0;
    final effectiveSpans = <InlineSpan>[
      if (firstLineIndent)
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: SizedBox(width: settings.fontSize * 1.5),
        ),
      ...spans,
    ];

    return SelectableText.rich(
      TextSpan(style: baseStyle, children: effectiveSpans),
      textAlign: textAlign,
      onTap: () => onBlockTap(block),
      contextMenuBuilder: (ctx, editableTextState) {
        final sel = editableTextState.textEditingValue.selection;
        final items = List<ContextMenuButtonItem>.of(
          editableTextState.contextMenuButtonItems,
        );
        final rawStart = (sel.start - indentOffset).clamp(0, fullText.length);
        final rawEnd = (sel.end - indentOffset).clamp(rawStart, fullText.length);
        if (!sel.isCollapsed && rawEnd > rawStart) {
          final phrase = fullText.substring(rawStart, rawEnd).trim();
          if (phrase.isNotEmpty) {
            items.insertAll(0, [
              ContextMenuButtonItem(
                label: 'Nghe từ đây',
                onPressed: () {
                  ContextMenuController.removeAny();
                  onSpeakFromOffset?.call(block, rawStart);
                },
              ),
              ContextMenuButtonItem(
                label: 'Tô sáng',
                onPressed: () {
                  ContextMenuController.removeAny();
                  onPhraseHighlight?.call(block, phrase, rawStart, rawEnd);
                },
              ),
              ContextMenuButtonItem(
                label: 'Tham chiếu chéo',
                onPressed: () {
                  ContextMenuController.removeAny();
                  onPhraseCrossRef?.call(phrase);
                },
              ),
              ContextMenuButtonItem(
                label: 'Tạo trích dẫn',
                onPressed: () {
                  ContextMenuController.removeAny();
                  onPhraseQuote?.call(phrase);
                },
              ),
            ]);
          }
        }
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: editableTextState.contextMenuAnchors,
          buttonItems: items,
        );
      },
    );
  }

  Widget _buildBlock(
    BuildContext context,
    AppPalette palette,
    EpubBlock block, {
    EpubBlockType? prevBlockType,
  }) {
    final baseStyle = TextStyle(
      fontFamily: settings.fontFamily.fontName,
      fontSize: settings.fontSize,
      height: settings.lineHeight,
      color: palette.textPrimary,
      letterSpacing: 0.1,
    );

    if (block.type == EpubBlockType.image && block.imageBytes != null) {
      return Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Image.memory(
              block.imageBytes!,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 28,
                      color: palette.textSecondary,
                    ),
                    if (block.imageAlt != null &&
                        block.imageAlt!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        block.imageAlt!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (block.imageAlt != null && block.imageAlt!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              block.imageAlt!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      );
    }

    if (block.type == EpubBlockType.table && block.tableRows.isNotEmpty) {
      return Container(
        key: keyForBlock(block.id),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: palette.border),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(palette.accentSoft),
            columns: [
              for (final cell in block.tableRows.first)
                DataColumn(
                  label: Text(
                    cell,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
            rows: [
              for (final row in block.tableRows.skip(1))
                DataRow(
                  cells: [
                    for (var i = 0; i < block.tableRows.first.length; i++)
                      DataCell(
                        Text(i < row.length ? row[i] : ''),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    }

    final isSpoken =
        activeTtsBlockId != null &&
        (activeTtsBlockId == block.id ||
            activeTtsBlockId == block.canonicalId);
    (int start, int end)? spokenWord;
    if (isSpoken && activeWordRange != null) {
      final adjStart = activeWordRange!.$1 - block.sourceCharOffset;
      final adjEnd = activeWordRange!.$2 - block.sourceCharOffset;
      final rawLen = block.runs.fold<int>(0, (s, r) => s + r.text.length);
      if (adjEnd > 0 && adjStart < rawLen) {
        spokenWord = (
          adjStart.clamp(0, rawLen),
          adjEnd.clamp(0, rawLen),
        );
      }
    }

    if (block.type == EpubBlockType.poetry) {
      return Container(
        key: keyForBlock(block.id),
        padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
        decoration: BoxDecoration(
          color: isSpoken ? palette.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSpoken
              ? Border(left: BorderSide(color: palette.accent, width: 3))
              : null,
        ),
        child: _buildSelectableText(
          context: context,
          palette: palette,
          block: block,
          baseStyle: baseStyle.copyWith(
            fontStyle: FontStyle.italic,
            height: settings.lineHeight + 0.12,
          ),
          textAlign: TextAlign.left,
          highlight: highlights[block.id] ?? highlights[block.canonicalId],
          spokenWord: spokenWord,
        ),
      );
    }

    if (block.type == EpubBlockType.heading) {
      return Container(
        key: keyForBlock(block.id),
        padding: EdgeInsets.symmetric(
          horizontal: isSpoken ? 10 : 0,
          vertical: 6,
        ),
        decoration: isSpoken
            ? BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(10),
              )
            : null,
        child: _buildSelectableText(
          context: context,
          palette: palette,
          block: block,
          baseStyle: baseStyle.copyWith(
            fontSize: settings.fontSize + 5,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
          textAlign: settings.textAlign == ReaderTextAlign.center
              ? TextAlign.center
              : TextAlign.left,
          highlight: highlights[block.id] ?? highlights[block.canonicalId],
          spokenWord: spokenWord,
        ),
      );
    }

    if (block.type == EpubBlockType.bibliography) {
      return Container(
        key: keyForBlock(block.id),
        padding: const EdgeInsets.fromLTRB(18, 4, 8, 6),
        decoration: BoxDecoration(
          color: isSpoken ? palette.accentSoft : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: palette.gold.withValues(alpha: 0.65),
              width: 2,
            ),
          ),
        ),
        child: _buildSelectableText(
          context: context,
          palette: palette,
          block: block,
          baseStyle: baseStyle.copyWith(
            fontSize: (settings.fontSize - 1.5).clamp(13.0, 18.0),
            height: 1.55,
          ),
          textAlign: TextAlign.left,
          highlight: highlights[block.id] ?? highlights[block.canonicalId],
          spokenWord: spokenWord,
        ),
      );
    }

    final rawHighlight = highlights[block.id] ?? highlights[block.canonicalId];
    final highlight =
        (rawHighlight != null &&
            block.sourceCharOffset > 0 &&
            rawHighlight.startOffset != null &&
            rawHighlight.endOffset != null)
        ? ReaderHighlight(
            blockId: rawHighlight.blockId,
            chapterIndex: rawHighlight.chapterIndex,
            excerpt: rawHighlight.excerpt,
            color: rawHighlight.color,
            note: block.isContinuation ? null : rawHighlight.note,
            selectedText: rawHighlight.selectedText,
            startOffset: rawHighlight.startOffset! - block.sourceCharOffset,
            endOffset: rawHighlight.endOffset! - block.sourceCharOffset,
          )
        : rawHighlight;
    final refs = CrossReferencesData.matchInText(block.plainText);
    final hasWholeBlockHighlight =
        highlight != null && !highlight.isPhraseHighlight;
    final shouldIndent =
        block.type == EpubBlockType.paragraph &&
        !block.isContinuation &&
        prevBlockType != EpubBlockType.heading;

    final content = _buildSelectableText(
      context: context,
      palette: palette,
      block: block,
      baseStyle: baseStyle,
      textAlign: settings.textAlign.flutterAlign,
      highlight: highlight,
      spokenWord: spokenWord,
      firstLineIndent: shouldIndent,
    );

    final bgColor = isSpoken
        ? palette.accentSoft
        : (hasWholeBlockHighlight
              ? highlight.color.background
              : (block.type == EpubBlockType.blockquote
                    ? palette.surfaceElevated
                    : Colors.transparent));

    final wrapped = block.type == EpubBlockType.blockquote
        ? Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(AppSpacing.radiusSm),
              ),
              border: Border(
                left: BorderSide(
                  color: isSpoken ? palette.accent : palette.gold,
                  width: 3,
                ),
              ),
            ),
            child: content,
          )
        : AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: (hasWholeBlockHighlight || isSpoken)
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 7)
                : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
              border: isSpoken
                  ? Border(
                      left: BorderSide(color: palette.accent, width: 3),
                    )
                  : null,
            ),
            child: content,
          );

    return Container(
      key: keyForBlock(block.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          wrapped,
          if (highlight != null &&
              highlight.note != null &&
              highlight.note!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 13,
                    color: palette.gold,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      highlight.note!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (block.footnotes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: block.footnotes.map((fn) {
                  return InkWell(
                    borderRadius: AppSpacing.pillRadius,
                    onTap: () => showTransparentFootnote(
                      context,
                      content: fn.content,
                      fontFamily: settings.fontFamily.fontName,
                      fontSize: (settings.fontSize * 0.85).clamp(11.0, 28.0),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        '${fn.marker} Chú thích',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          if (refs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: refs.map((ref) {
                  final isWeb = ref.type == CrossReferenceType.web;
                  return InkWell(
                    borderRadius: AppSpacing.pillRadius,
                    onTap: () => onCrossRefTap(ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: AppSpacing.pillRadius,
                        border: Border.all(
                          color: palette.accent.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isWeb
                                ? Icons.public_rounded
                                : Icons.auto_stories_rounded,
                            size: 13,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            ref.keyword,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChapterFooterNav extends StatelessWidget {
  const _ChapterFooterNav({
    required this.hasPrev,
    required this.hasNext,
    required this.onPrev,
    required this.onNext,
  });

  final bool hasPrev;
  final bool hasNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (hasPrev)
            OutlinedButton.icon(
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
              label: const Text('Chương trước'),
            )
          else
            const SizedBox.shrink(),
          if (hasNext)
            FilledButton.icon(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              label: const Text('Chương tiếp'),
            ),
        ],
      ),
    );
  }
}
