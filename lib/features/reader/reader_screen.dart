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
import 'services/epub_parser.dart';
import 'services/reader_storage.dart';
import 'services/tts/bible_reference_tts_normalizer.dart';
import 'services/tts/device_tts_engine.dart';
import 'services/tts/tts_controller.dart';
import 'services/tts/tts_engine.dart';
import 'widgets/cross_reference_sheet.dart';
import 'widgets/original_document_view.dart';
import 'widgets/page_curl_view.dart';
import 'widgets/reader_settings_sheet.dart';
import 'widgets/reader_toc_sheet.dart';
import 'widgets/transparent_footnote_dialog.dart';
import 'widgets/tts_player_bar.dart';

/// Màn hình đọc sách lấy cảm hứng từ Apple Books:
/// - Hiển thị EPUB thật (đậm, nghiêng, trích dẫn, mục lục, hình ảnh).
/// - Nghe sách tiếng Việt (TTS) với tô sáng từng từ & chạy nền màn hình khoá / Dynamic Island.
/// - Bôi đen cụm từ để highlight, tham chiếu chéo TẤT CẢ sách trong thư viện & liên kết Internet.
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
  List<ReaderBookmark> _bookmarks = [];
  Map<String, ReaderHighlight> _highlights = {};

  late final PageController _pageController;
  final ScrollController _scrollController = ScrollController();
  late final TtsController _ttsController;
  final Map<String, GlobalKey> _blockKeys = {};

  List<Book> get _allLibraryBooks =>
      widget.libraryStore?.books ?? MockData.books;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _ttsController = TtsController(
      engine: widget.ttsEngine ?? DeviceTtsEngine(),
      bookTitle: widget.book.title,
      author: widget.book.author,
      chapterTitle: widget.book.title,
      voiceName: widget.voiceName ?? 'Thục Đoan',
    );
    _ttsController.onActiveBlockChanged = _scrollToActiveBlock;
    _ttsController.addListener(_handleTtsChanged);
    _initializeReader();
  }

  @override
  void dispose() {
    _ttsController.removeListener(_handleTtsChanged);
    _ttsController.dispose();
    _pageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleTtsChanged() {
    if (mounted) setState(() {});
  }

  void _scrollToActiveBlock(String blockId) {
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
        docFuture = Future<EpubDocument>(() {
          final parsed = EpubParser.parseBytes(widget.book.epubBytes!);
          if (parsed.chapters.isEmpty ||
              parsed.chapters.every((c) => c.blocks.isEmpty)) {
            return _buildLocalFallbackDocument();
          }
          return parsed;
        });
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
              (widget.book.epubBytes != null &&
                  doc.chapters.isNotEmpty &&
                  (doc.chapters[initialChapter].rawHtml?.isNotEmpty ?? false)));

      if (!mounted) return;
      setState(() {
        _document = doc;
        _settings = settings;
        _chapterIndex = initialChapter;
        _bookmarks = bookmarks;
        _highlights = highlights;
        _useOriginalDesign = hasImportedOriginal;
        _loading = false;
      });
      if (doc.chapters.isNotEmpty) {
        _ttsController.setChapterBlocks(doc.chapters[initialChapter].blocks);
      }

      if (_settings.layoutMode == ReaderLayoutMode.paged &&
          initialChapter > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) {
            _pageController.jumpToPage(initialChapter);
          }
        });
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
    return (_chapterIndex + 1) / doc.chapters.length;
  }

  Future<void> _saveCurrentPosition(int chapterIndex, {int blockIndex = 0}) {
    final doc = _document;
    final total = (doc == null || doc.chapters.isEmpty)
        ? 1
        : doc.chapters.length;
    return ReaderStorage.savePosition(
      widget.book.id,
      ReadingPosition(
        chapterIndex: chapterIndex,
        blockIndex: blockIndex,
        progress: (chapterIndex + 1) / total,
      ),
    );
  }

  void _syncChapterBlocks(int index) {
    final doc = _document;
    if (doc == null || index < 0 || index >= doc.chapters.length) return;
    _ttsController.setChapterBlocks(doc.chapters[index].blocks);
  }

  void _jumpToChapter(int index) {
    final doc = _document;
    if (doc == null || index < 0 || index >= doc.chapters.length) return;
    setState(() => _chapterIndex = index);
    _syncChapterBlocks(index);
    _saveCurrentPosition(index);

    if (_settings.layoutMode == ReaderLayoutMode.paged &&
        _pageController.hasClients) {
      _pageController.animateToPage(
        index,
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
    setState(() => _settings = next);
    ReaderStorage.saveSettings(next);

    if (switchedToPaged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_chapterIndex);
        }
      });
    }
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
          voiceName: widget.voiceName,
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
        libraryResults: libraryResults,
        webLinks: webLinks,
        allBooks: allBooks,
        onOpenBook: _openTargetBook,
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
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _openCrossLibrarySearch(phraseText ?? block.plainText);
                  },
                  icon: const Icon(Icons.auto_stories_outlined, size: 18),
                  label: const Text('Tham chiếu chéo toàn thư viện & Internet'),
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
    final dimOpacity = ((1.0 - _settings.brightness) * 0.65).clamp(0.0, 0.55);
    final originalHtml = _activeOriginalHtml;
    final showOriginal = _useOriginalDesign && originalHtml != null;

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
              bottomPadding: _ttsController.isVisible ? 185 : 100,
              textAlignCss: _settings.textAlign.cssValue,
              onTapToggleChrome: () =>
                  setState(() => _showChrome = !_showChrome),
            )
          else if (_document != null && _document!.chapters.isNotEmpty)
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _showChrome = !_showChrome),
              child: _settings.layoutMode == ReaderLayoutMode.paged
                  ? BookPageTurnView(
                      controller: _pageController,
                      itemCount: _document!.chapters.length,
                      onTapCenter: () =>
                          setState(() => _showChrome = !_showChrome),
                      onPageChanged: (index) {
                        setState(() => _chapterIndex = index);
                        _syncChapterBlocks(index);
                        _ttsController.updateMetadata(
                          chapterTitle: _document!.chapters[index].title,
                        );
                        _saveCurrentPosition(index);
                      },
                      itemBuilder: (context, index) {
                        return _ChapterContentView(
                          chapter: _document!.chapters[index],
                          settings: _settings,
                          highlights: _highlights,
                          activeTtsBlockId: _ttsController.activeBlockId,
                          activeWordRange: _ttsController.activeWordRange,
                          keyForBlock: _keyForBlock,
                          onBlockTap: _openHighlightSheet,
                          onPhraseHighlight: (block, text, start, end) =>
                              _openHighlightSheet(
                                block,
                                selectedText: text,
                                startOffset: start,
                                endOffset: end,
                              ),
                          onPhraseCrossRef: _openCrossLibrarySearch,
                          onCrossRefTap: _openCrossReference,
                          bottomPadding: _ttsController.isVisible ? 185 : 115,
                        );
                      },
                    )
                  : _ChapterContentView(
                      scrollController: _scrollController,
                      chapter: _document!.chapters[_chapterIndex],
                      settings: _settings,
                      highlights: _highlights,
                      activeTtsBlockId: _ttsController.activeBlockId,
                      activeWordRange: _ttsController.activeWordRange,
                      keyForBlock: _keyForBlock,
                      onBlockTap: _openHighlightSheet,
                      onPhraseHighlight: (block, text, start, end) =>
                          _openHighlightSheet(
                            block,
                            selectedText: text,
                            startOffset: start,
                            endOffset: end,
                          ),
                      onPhraseCrossRef: _openCrossLibrarySearch,
                      onCrossRefTap: _openCrossReference,
                      bottomPadding: _ttsController.isVisible ? 185 : 115,
                      footer: _ChapterFooterNav(
                        hasPrev: _chapterIndex > 0,
                        hasNext: _chapterIndex < _document!.chapters.length - 1,
                        onPrev: () => _jumpToChapter(_chapterIndex - 1),
                        onNext: () => _jumpToChapter(_chapterIndex + 1),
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
                color: palette.background.withValues(alpha: 0.94),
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
                            _document!.chapters.isNotEmpty
                                ? _document!.chapters[_chapterIndex].title
                                : widget.book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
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

          // Thanh điều khiển nghe audio + thanh tiến độ dưới cùng
          if (!_loading && _document != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_ttsController.isVisible)
                    TtsPlayerBar(controller: _ttsController),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: _showChrome ? null : 0,
                    child: _showChrome
                        ? Container(
                            color: palette.background.withValues(alpha: 0.94),
                            child: SafeArea(
                              top: false,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.xs,
                                  AppSpacing.lg,
                                  AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: palette.border),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Chương ${_document!.chapters.isEmpty ? 0 : _chapterIndex + 1}/${_document!.chapters.length}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                        Text(
                                          '${(_overallProgress * 100).round()}% · ${_settings.layoutMode.label}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                    if (_document!.chapters.length > 1)
                                      Slider(
                                        value: _chapterIndex.toDouble(),
                                        min: 0,
                                        max: (_document!.chapters.length - 1)
                                            .toDouble(),
                                        divisions:
                                            _document!.chapters.length - 1,
                                        onChanged: (value) =>
                                            _jumpToChapter(value.round()),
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

class _ChapterContentView extends StatelessWidget {
  const _ChapterContentView({
    required this.chapter,
    required this.settings,
    required this.highlights,
    required this.activeTtsBlockId,
    required this.keyForBlock,
    required this.onBlockTap,
    required this.onCrossRefTap,
    this.activeWordRange,
    this.onPhraseHighlight,
    this.onPhraseCrossRef,
    this.scrollController,
    this.footer,
    this.bottomPadding = 115,
  });

  final EpubChapter chapter;
  final ReaderSettings settings;
  final Map<String, ReaderHighlight> highlights;
  final String? activeTtsBlockId;
  final (int start, int end)? activeWordRange;
  final GlobalKey Function(String blockId) keyForBlock;
  final ValueChanged<EpubBlock> onBlockTap;
  final void Function(EpubBlock block, String text, int start, int end)?
  onPhraseHighlight;
  final ValueChanged<String>? onPhraseCrossRef;
  final ValueChanged<CrossReference> onCrossRefTap;
  final ScrollController? scrollController;
  final Widget? footer;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(24, 86, 24, bottomPadding),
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
              prevBlockType: i > 0 ? chapter.blocks[i - 1].type : null,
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
    var cursor = 0;
    for (final run in block.runs) {
      for (var i = 0; i < run.text.length && cursor < fullText.length; i++) {
        boldFlags[cursor] = run.isBold;
        italicFlags[cursor] = run.isItalic;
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
          italicFlags[i] != italicFlags[i - 1]) {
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
      final inPhraseHl = hlStart != null && hlEnd != null && a >= hlStart && b <= hlEnd;
      final inSpokenWord = wStart >= 0 && wEnd > wStart && a >= wStart && b <= wEnd;

      spans.add(
        TextSpan(
          text: fullText.substring(a, b),
          style: TextStyle(
            fontWeight: (boldFlags[a] || inSpokenWord)
                ? FontWeight.w700
                : FontWeight.w400,
            fontStyle: italicFlags[a] ? FontStyle.italic : FontStyle.normal,
            backgroundColor: inSpokenWord
                ? palette.accent.withValues(alpha: 0.30)
                : (inPhraseHl ? highlight!.color.background : null),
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

    final isSpoken = activeTtsBlockId == block.id;
    final spokenWord = isSpoken ? activeWordRange : null;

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
          highlight: highlights[block.id],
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
          highlight: highlights[block.id],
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
          highlight: highlights[block.id],
          spokenWord: spokenWord,
        ),
      );
    }

    final highlight = highlights[block.id];
    final refs = CrossReferencesData.matchInText(block.plainText);
    final hasWholeBlockHighlight =
        highlight != null && !highlight.isPhraseHighlight;
    final shouldIndent = block.type == EpubBlockType.paragraph &&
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
                      fontSize: (settings.fontSize - 1).clamp(13.5, 19.0),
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
