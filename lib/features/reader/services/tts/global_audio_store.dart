import 'package:flutter/foundation.dart';

import '../../../../data/models/book.dart';
import '../../models/epub_document.dart';
import 'tts_controller.dart';
import 'tts_engine.dart';
import 'tts_settings_store.dart';

/// Phiên nghe sách **toàn cục** (kiểu Lazibook):
/// - Giữ âm thanh chạy **xuyên suốt** khi người dùng rời khỏi trang đọc sang Thư viện,
///   Cộng đồng, Nhóm nhỏ, Cầu thay hoặc khoá màn hình.
/// - Tự động chuyển chương liên tục ngay cả khi ứng dụng đang thu nhỏ (mini-player).
/// - Đồng bộ giọng đọc từ `TtsSettingsStore` mọi lúc.
class GlobalAudioStore extends ChangeNotifier {
  GlobalAudioStore({required TtsSettingsStore ttsSettingsStore})
    : _ttsSettingsStore = ttsSettingsStore {
    _ttsSettingsStore.addListener(_onVoiceSettingsChanged);
  }

  final TtsSettingsStore _ttsSettingsStore;

  Book? _activeBook;
  EpubDocument? _activeDocument;
  int _activeChapterIndex = 0;
  TtsController? _controller;
  String _lastVoiceSignature = '';

  Book? get activeBook => _activeBook;
  EpubDocument? get activeDocument => _activeDocument;
  int get activeChapterIndex => _activeChapterIndex;
  TtsController? get controller => _controller;

  bool get hasActiveSession =>
      _activeBook != null && _controller != null && _controller!.isVisible;

  String get _voiceSignature =>
      '${_ttsSettingsStore.provider.name}|${_ttsSettingsStore.voiceId}|${_ttsSettingsStore.serverUrl}|${_ttsSettingsStore.apiKey}|${_ttsSettingsStore.deviceVoiceName}';

  /// Cấp phát hoặc tái sử dụng `TtsController` cho cuốn sách đang mở.
  /// Nếu sách đang được phát nền và người dùng mở lại chính sách đó, giữ nguyên vị trí câu đang nghe!
  TtsController attachSession({
    required Book book,
    required EpubDocument document,
    required int chapterIndex,
    TtsEngine? overrideEngine,
    String? overrideVoiceName,
  }) {
    if (_activeBook?.id == book.id &&
        _controller != null &&
        overrideEngine == null) {
      _activeBook = book;
      _activeDocument = document;
      if (!_controller!.isPlaying && chapterIndex != _activeChapterIndex) {
        _activeChapterIndex = chapterIndex.clamp(0, document.chapters.length - 1);
        _syncChapterToController();
      }
      _wireChapterAutoAdvance();
      notifyListeners();
      return _controller!;
    }

    _disposeControllerInternal();
    _activeBook = book;
    _activeDocument = document;
    _activeChapterIndex = document.chapters.isEmpty
        ? 0
        : chapterIndex.clamp(0, document.chapters.length - 1);
    _lastVoiceSignature = _voiceSignature;

    final engine =
        overrideEngine ?? _ttsSettingsStore.buildEngine(bookId: book.id);
    final voiceName =
        overrideVoiceName ??
        (_ttsSettingsStore.provider == TtsProviderType.device
            ? 'Giọng máy'
            : _ttsSettingsStore.voiceId);

    final ctrl = TtsController(
      engine: engine,
      bookTitle: book.title,
      author: book.author,
      chapterTitle: document.chapters.isNotEmpty
          ? document.chapters[_activeChapterIndex].title
          : book.title,
      voiceName: voiceName,
    );
    _controller = ctrl;
    _controller!.addListener(_forwardChange);
    _syncChapterToController();
    _wireChapterAutoAdvance();
    notifyListeners();
    return ctrl;
  }

  void updateActiveChapter(int chapterIndex) {
    final doc = _activeDocument;
    if (doc == null || doc.chapters.isEmpty) return;
    final safe = chapterIndex.clamp(0, doc.chapters.length - 1);
    if (safe == _activeChapterIndex) return;
    final wasPlaying = _controller?.isPlaying ?? false;
    _activeChapterIndex = safe;
    _syncChapterToController(resetIndex: true);
    notifyListeners();
    if (wasPlaying && _controller != null) {
      _controller!.playAt(0);
    }
  }

  void _syncChapterToController({bool resetIndex = false}) {
    final doc = _activeDocument;
    final ctrl = _controller;
    if (doc == null || ctrl == null || doc.chapters.isEmpty) return;
    final ch = doc.chapters[_activeChapterIndex];
    ctrl.setChapterBlocks(ch.blocks, resetIndex: resetIndex);
    ctrl.updateMetadata(chapterTitle: ch.title);
  }

  void _wireChapterAutoAdvance() {
    final ctrl = _controller;
    if (ctrl == null) return;
    ctrl.autoAdvanceChapter = true;
    ctrl.onChapterComplete = () async {
      final doc = _activeDocument;
      if (doc == null) return false;
      var nextIdx = _activeChapterIndex + 1;
      while (nextIdx < doc.chapters.length) {
        final hasReadable = doc.chapters[nextIdx].blocks.any(
          TtsController.isSpeakableBlock,
        );
        if (hasReadable) {
          _activeChapterIndex = nextIdx;
          _syncChapterToController(resetIndex: true);
          notifyListeners();
          await ctrl.playAt(0, fromCompletion: true);
          return true;
        }
        nextIdx++;
      }
      return false;
    };
  }

  void _onVoiceSettingsChanged() {
    final ctrl = _controller;
    final book = _activeBook;
    if (ctrl == null || book == null) return;
    final sig = _voiceSignature;
    if (sig == _lastVoiceSignature) return;
    _lastVoiceSignature = sig;
    ctrl.swapEngine(
      _ttsSettingsStore.buildEngine(bookId: book.id),
      voiceName: _ttsSettingsStore.provider == TtsProviderType.device
          ? 'Giọng máy'
          : _ttsSettingsStore.voiceId,
    );
    notifyListeners();
  }

  void _forwardChange() => notifyListeners();

  Future<void> stopSession() async {
    final ctrl = _controller;
    if (ctrl != null) {
      await ctrl.stopAndHide();
    }
    notifyListeners();
  }

  void _disposeControllerInternal() {
    final old = _controller;
    if (old != null) {
      old.removeListener(_forwardChange);
      old.onActiveBlockChanged = null;
      old.onChapterComplete = null;
      old.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _ttsSettingsStore.removeListener(_onVoiceSettingsChanged);
    _disposeControllerInternal();
    super.dispose();
  }
}
