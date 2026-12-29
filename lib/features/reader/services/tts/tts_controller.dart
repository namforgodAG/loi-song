import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/epub_document.dart';
import 'background_audio_bridge.dart';
import 'bible_reference_tts_normalizer.dart';
import 'tts_engine.dart';

/// Điều phối toàn bộ trạng thái nghe sách tiếng Việt:
/// - Phát / Tạm dừng / Tua tới & lùi theo từng đoạn văn.
/// - Tốc độ đọc (0.75x - 2.0x).
/// - Hẹn giờ tắt (15p / 30p / hết chương).
/// - Tô sáng **từng từ** theo thời gian thực khi giọng đọc chạy qua.
/// - Đồng bộ trạng thái ra **Màn hình khoá** & **Dynamic Island** khi chạy nền song song.
class TtsController extends ChangeNotifier {
  TtsController({
    required TtsEngine engine,
    BackgroundAudioBridge? backgroundBridge,
    this.bookTitle = '',
    this.author = '',
    this.chapterTitle = '',
    this.voiceName = 'Thục Đoan',
  }) : _engine = engine,
       _backgroundBridge = backgroundBridge ?? BackgroundAudioBridge() {
    _wireEngine(_engine);
    _backgroundBridge.onMediaAction = _handleMediaAction;
  }

  static const List<double> speedOptions = [
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
    2.5,
  ];

  TtsEngine _engine;
  final BackgroundAudioBridge _backgroundBridge;

  void _wireEngine(TtsEngine engine) {
    engine.onParagraphComplete = _handleParagraphComplete;
    engine.onError = (message) {
      _lastError = message;
      _isPlaying = false;
      _stopWordTimer();
      _syncBackground();
      notifyListeners();
    };
    if (engine is WordProgressTtsEngine) {
      engine.onWordProgress = _handleNativeWordProgress;
    }
  }

  static final RegExp _speakableTextPattern = RegExp(
    r'[\p{L}\p{N}]',
    unicode: true,
  );

  /// Kiểm tra chuỗi có ít nhất 1 chữ cái hoặc chữ số đọc được (loại bỏ dòng ngăn cách `* * *`, `---`, `❦`).
  static bool isSpeakableText(String text) =>
      _speakableTextPattern.hasMatch(text);

  /// Kiểm tra khối nội dung EPUB có thể gửi cho bộ đọc TTS mà không bị treo im lặng.
  static bool isSpeakableBlock(EpubBlock block) =>
      block.type != EpubBlockType.image && isSpeakableText(block.plainText);

  /// Đổi giọng đọc ngay khi đang nghe (từ nút "Giọng đọc" trên thanh dưới cùng).
  Future<void> swapEngine(TtsEngine engine, {String? voiceName}) async {
    final wasPlaying = _isPlaying;
    ++_playSessionId;
    final old = _engine;
    old.onParagraphComplete = null;
    old.onError = null;
    if (old is WordProgressTtsEngine) {
      old.onWordProgress = null;
    }
    await old.stop();
    _engine = engine;
    _wireEngine(engine);
    if (voiceName != null) this.voiceName = voiceName;
    notifyListeners();
    unawaited(old.dispose());
    if (wasPlaying && _currentIndex >= 0) {
      await playAt(_currentIndex);
    } else {
      _syncBackground();
    }
  }

  /// Nhận lệnh từ Màn hình khoá / Dynamic Island / tai nghe Bluetooth.
  void _handleMediaAction(String action) {
    switch (action) {
      case 'play':
        if (!_isPlaying) openAndTogglePlay();
      case 'pause':
        if (_isPlaying) pause();
      case 'toggle':
        _isPlaying ? pause() : openAndTogglePlay();
      case 'next':
        nextParagraph();
      case 'prev':
      case 'previous':
        previousParagraph();
      case 'stop':
        stopAndHide();
    }
  }

  String bookTitle;
  String author;
  String chapterTitle;
  String voiceName;

  List<EpubBlock> _readableBlocks = [];
  int _currentIndex = -1;
  bool _isPlaying = false;
  bool _isVisible = false;
  double _speed = 1.0;
  SleepTimerMode _sleepTimerMode = SleepTimerMode.off;
  Timer? _sleepTimer;
  Timer? _fadeTimer;
  DateTime? _sleepDeadline;
  String? _lastError;
  int _playSessionId = 0;
  int _lastCompletedSessionId = -1;

  // Theo dõi vị trí từ đang đọc trong đoạn hiện tại
  NormalizedTtsResult? _normalized;
  int? _activeWordStart;
  int? _activeWordEnd;
  bool _receivedNativeWordEvent = false;
  Timer? _wordTimer;
  List<(int start, int end)> _wordSpans = const [];
  int _wordCursor = 0;

  /// Chuỗi thực tế đã chuẩn hóa địa chỉ Kinh Thánh để gửi cho bộ đọc TTS.
  String get activeSpokenText => _normalized?.spokenText ?? activeBlockText;

  ValueChanged<String>? onActiveBlockChanged;

  /// Gọi khi đọc xong câu cuối của chương hiện tại để tự động chuyển sang chương tiếp theo (kiểu Lazibook).
  Future<bool> Function()? onChapterComplete;

  /// Cho phép bật/tắt tự chuyển chương liên tục.
  bool autoAdvanceChapter = true;

  bool get isPlaying => _isPlaying;
  bool get isVisible => _isVisible;
  double get speed => _speed;
  SleepTimerMode get sleepTimerMode => _sleepTimerMode;
  TtsProviderType get providerType => _engine.providerType;
  String? get lastError => _lastError;

  int get currentIndex => _currentIndex;
  int get totalBlocks => _readableBlocks.length;

  /// Khoảng ký tự `[start, end)` của từ đang được đọc trong đoạn hiện tại.
  (int start, int end)? get activeWordRange {
    if (_activeWordStart == null || _activeWordEnd == null) return null;
    if (_activeWordEnd! <= _activeWordStart!) return null;
    return (_activeWordStart!, _activeWordEnd!);
  }

  String get activeWordText {
    final range = activeWordRange;
    final text = activeBlockText;
    if (range == null || text.isEmpty) return '';
    final s = range.$1.clamp(0, text.length);
    final e = range.$2.clamp(s, text.length);
    return text.substring(s, e).trim();
  }

  String get activeBlockText {
    if (_currentIndex < 0 || _currentIndex >= _readableBlocks.length) {
      return '';
    }
    return _readableBlocks[_currentIndex].plainText;
  }

  String? get activeBlockId {
    if (_currentIndex < 0 || _currentIndex >= _readableBlocks.length) {
      return null;
    }
    return _readableBlocks[_currentIndex].id;
  }

  NowPlayingSnapshot get nowPlayingSnapshot => NowPlayingSnapshot(
    bookTitle: bookTitle,
    author: author,
    chapterTitle: chapterTitle,
    voiceName: voiceName,
    isPlaying: _isPlaying,
    isVisible: _isVisible,
    speed: _speed,
    paragraphIndex: _currentIndex < 0 ? 0 : _currentIndex,
    totalParagraphs: _readableBlocks.length,
    activeWord: activeWordText,
    activeParagraph: activeBlockText,
  );

  void updateMetadata({
    String? bookTitle,
    String? author,
    String? chapterTitle,
    String? voiceName,
  }) {
    if (bookTitle != null) this.bookTitle = bookTitle;
    if (author != null) this.author = author;
    if (chapterTitle != null) this.chapterTitle = chapterTitle;
    if (voiceName != null) this.voiceName = voiceName;
    if (_isVisible) _syncBackground();
  }

  void setChapterBlocks(List<EpubBlock> blocks, {bool resetIndex = false}) {
    final filtered = blocks.where(isSpeakableBlock).toList();
    _readableBlocks = filtered;
    if (resetIndex) {
      _currentIndex = -1;
    } else if (_currentIndex >= filtered.length) {
      _currentIndex = filtered.isEmpty ? -1 : 0;
    }
    _clearWordHighlight();
    notifyListeners();
  }

  Future<void> openAndTogglePlay({int startIndex = 0}) async {
    _isVisible = true;
    if (_isPlaying) {
      await pause();
    } else {
      final target = _currentIndex >= 0
          ? _currentIndex
          : startIndex.clamp(0, (_readableBlocks.length - 1).clamp(0, 999));
      await playAt(target);
    }
  }

  /// Bắt đầu nghe ngay từ một đoạn văn cụ thể ("Nghe từ đây" kiểu Lazibook).
  Future<void> playBlockById(String blockId, {int charOffset = 0}) async {
    final idx = _readableBlocks.indexWhere((b) => b.id == blockId);
    if (idx >= 0) {
      await playAt(idx, charOffset: charOffset);
    } else if (_readableBlocks.isNotEmpty) {
      await playAt(0);
    }
  }

  /// Tìm đoạn khớp với văn bản được chạm/chọn (bỏ qua khác biệt khoảng trắng) và đọc ngay từ vị trí đó.
  Future<bool> playMatchingText(String query, {int charOffset = 0}) async {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    final q = norm(query);
    if (q.isEmpty || _readableBlocks.isEmpty) return false;
    final probe = q.length > 36 ? q.substring(0, 36) : q;

    var hit = _readableBlocks.indexWhere((b) => norm(b.plainText).contains(probe));
    if (hit < 0 && q.length > 14) {
      final shortProbe = q.substring(0, 14);
      hit = _readableBlocks.indexWhere(
        (b) => norm(b.plainText).contains(shortProbe),
      );
    }
    if (hit < 0) return false;

    final raw = _readableBlocks[hit].plainText;
    final safeOffset = charOffset > 0
        ? charOffset.clamp(0, (raw.length - 1).clamp(0, raw.length))
        : 0;
    await playAt(hit, charOffset: safeOffset);
    return true;
  }

  int _blockCharOffset = 0;

  Future<void> playAt(
    int index, {
    int charOffset = 0,
    bool fromCompletion = false,
  }) async {
    if (_readableBlocks.isEmpty) return;
    final safeIndex = index.clamp(0, _readableBlocks.length - 1);
    final block = _readableBlocks[safeIndex];
    final fullText = block.plainText;

    // Nếu người dùng bấm/chọn giữa đoạn văn -> lùi về đầu từ gần nhất và đọc từ đúng chỗ đó.
    var startOffset = charOffset.clamp(0, fullText.length);
    if (startOffset > 0 && startOffset < fullText.length) {
      while (startOffset > 0 &&
          !RegExp(r'\s').hasMatch(fullText[startOffset - 1])) {
        startOffset--;
      }
    }
    if (startOffset >= fullText.length) startOffset = 0;
    var spokenSource =
        startOffset > 0 ? fullText.substring(startOffset) : fullText;

    // Nếu người dùng chạm ngay sát dấu chấm cuối đoạn, tự nhảy sang đoạn kế tiếp hoặc đọc lại đoạn đó.
    if (startOffset > 0 && !isSpeakableText(spokenSource)) {
      if (safeIndex + 1 < _readableBlocks.length) {
        return playAt(safeIndex + 1, fromCompletion: fromCompletion);
      }
      startOffset = 0;
      spokenSource = fullText;
    }

    final sessionId = ++_playSessionId;
    _currentIndex = safeIndex;
    _isVisible = true;
    _isPlaying = true;
    _lastError = null;
    _receivedNativeWordEvent = false;
    _blockCharOffset = startOffset;

    final normalized = BibleReferenceTtsNormalizer.normalizeWithSpans(
      spokenSource,
    );
    _normalized = normalized;
    _startWordTracker(normalized);
    onActiveBlockChanged?.call(block.id);
    _syncBackground();
    notifyListeners();

    if (!fromCompletion) {
      await _engine.stop();
      if (sessionId != _playSessionId || !_isPlaying) return;
    }
    if (_engine is VolumeTtsEngine) {
      unawaited((_engine as VolumeTtsEngine).setVolume(1.0));
    }
    await _engine.speak(normalized.spokenText, speed: _speed);
    if (sessionId != _playSessionId || !_isPlaying) return;
    _prefetchNext(safeIndex + 1);
  }

  /// Tải trước ngầm câu/đoạn kế tiếp trong lúc câu hiện tại đang đọc để chuyển đoạn không có khoảng lặng.
  void _prefetchNext(int nextIdx) {
    final eng = _engine;
    if (eng is! PrefetchTtsEngine) return;
    if (nextIdx < 0 || nextIdx >= _readableBlocks.length) return;
    final nextText = BibleReferenceTtsNormalizer.normalize(
      _readableBlocks[nextIdx].plainText,
    );
    if (nextText.isNotEmpty) {
      unawaited(eng.prefetch(nextText, speed: _speed));
    }
  }

  Future<void> pause() async {
    ++_playSessionId;
    _isPlaying = false;
    _stopWordTimer();
    _syncBackground();
    notifyListeners();
    await _engine.pause();
  }

  Future<void> stopAndHide() async {
    ++_playSessionId;
    _isPlaying = false;
    _isVisible = false;
    _currentIndex = -1;
    _cancelSleepTimer();
    _clearWordHighlight();
    _backgroundBridge.stop();
    notifyListeners();
    await _engine.stop();
  }

  Future<void> nextParagraph() async {
    if (_readableBlocks.isEmpty) return;
    if (_currentIndex + 1 < _readableBlocks.length) {
      await playAt(_currentIndex + 1);
    } else if (autoAdvanceChapter && onChapterComplete != null) {
      final advanced = await onChapterComplete!();
      if (!advanced) {
        _isPlaying = false;
        _clearWordHighlight();
        _syncBackground();
        notifyListeners();
        await _engine.stop();
      }
    } else {
      _isPlaying = false;
      _clearWordHighlight();
      _syncBackground();
      notifyListeners();
      await _engine.stop();
    }
  }

  Future<void> previousParagraph() async {
    if (_readableBlocks.isEmpty) return;
    final target = (_currentIndex - 1).clamp(0, _readableBlocks.length - 1);
    await playAt(target);
  }

  Future<void> setSpeed(double newSpeed) async {
    _speed = newSpeed;
    if (_isPlaying && !_receivedNativeWordEvent) {
      _scheduleWordTimer();
    }
    _syncBackground();
    notifyListeners();
    await _engine.setSpeed(newSpeed);
  }

  void cycleSpeed() {
    final idx = speedOptions.indexOf(_speed);
    final nextIdx = (idx + 1) % speedOptions.length;
    setSpeed(speedOptions[nextIdx]);
  }

  void setSleepTimer(SleepTimerMode mode) {
    _cancelSleepTimer();
    _sleepTimerMode = mode;
    final duration = mode.duration;
    if (duration != null) {
      _sleepDeadline = DateTime.now().add(duration);
      // Bắt đầu giảm âm lượng mượt trong 10 giây cuối trước khi tạm dừng (kiểu Lazibook)
      final fadeDelay = duration > const Duration(seconds: 12)
          ? duration - const Duration(seconds: 10)
          : Duration.zero;
      if (_engine is VolumeTtsEngine && duration > const Duration(seconds: 12)) {
        _fadeTimer = Timer(fadeDelay, () {
          var step = 0;
          _fadeTimer = Timer.periodic(const Duration(seconds: 1), (t) {
            step++;
            final vol = (1.0 - step * 0.09).clamp(0.1, 1.0);
            if (_engine is VolumeTtsEngine) {
              unawaited((_engine as VolumeTtsEngine).setVolume(vol));
            }
            if (step >= 10 || !_isPlaying) t.cancel();
          });
        });
      }
      _sleepTimer = Timer(duration, () async {
        _sleepTimerMode = SleepTimerMode.off;
        _sleepDeadline = null;
        await pause();
        if (_engine is VolumeTtsEngine) {
          unawaited((_engine as VolumeTtsEngine).setVolume(1.0));
        }
      });
    }
    notifyListeners();
  }

  String get sleepTimerBadge {
    if (_sleepTimerMode == SleepTimerMode.off) return 'Hẹn giờ';
    if (_sleepTimerMode == SleepTimerMode.endOfChapter) return 'Hết chương';
    if (_sleepDeadline == null) return _sleepTimerMode.label;
    final remaining = _sleepDeadline!.difference(DateTime.now());
    final mins = remaining.inMinutes.clamp(1, 99);
    return '${mins}p';
  }

  void _handleNativeWordProgress(int start, int end) {
    if (!_isPlaying) return;
    _receivedNativeWordEvent = true;
    _stopWordTimer();
    final mapped = _normalized?.mapToDisplayRange(start, end) ?? (start, end);
    _activeWordStart = mapped.$1 + _blockCharOffset;
    _activeWordEnd = mapped.$2 + _blockCharOffset;
    _syncBackground();
    notifyListeners();
  }

  void _startWordTracker(NormalizedTtsResult normalized) {
    _stopWordTimer();
    final matches = RegExp(r'\S+').allMatches(normalized.spokenText);
    _wordSpans = matches.map((m) {
      final mapped = normalized.mapToDisplayRange(m.start, m.end);
      return (mapped.$1 + _blockCharOffset, mapped.$2 + _blockCharOffset);
    }).toList();
    _wordCursor = 0;
    if (_wordSpans.isNotEmpty) {
      _activeWordStart = _wordSpans.first.$1;
      _activeWordEnd = _wordSpans.first.$2;
      _scheduleWordTimer();
    } else {
      _activeWordStart = null;
      _activeWordEnd = null;
    }
  }

  void _scheduleWordTimer() {
    _stopWordTimer();
    if (!_isPlaying || _wordSpans.isEmpty) return;
    // Trung bình tiếng Việt đọc khoảng ~250 từ/phút ở 1.0x (~240ms/tiếng).
    final msPerWord = (260 / _speed.clamp(0.5, 2.5)).round().clamp(90, 600);
    _wordTimer = Timer.periodic(Duration(milliseconds: msPerWord), (_) {
      if (!_isPlaying || _receivedNativeWordEvent) {
        _stopWordTimer();
        return;
      }
      if (_wordCursor + 1 < _wordSpans.length) {
        _wordCursor++;
        final span = _wordSpans[_wordCursor];
        _activeWordStart = span.$1;
        _activeWordEnd = span.$2;
        _syncBackground();
        notifyListeners();
      } else {
        _stopWordTimer();
      }
    });
  }

  void _stopWordTimer() {
    _wordTimer?.cancel();
    _wordTimer = null;
  }

  void _clearWordHighlight() {
    _stopWordTimer();
    _normalized = null;
    _activeWordStart = null;
    _activeWordEnd = null;
    _wordSpans = const [];
    _wordCursor = 0;
    _blockCharOffset = 0;
  }

  void _syncBackground() {
    _backgroundBridge.sync(nowPlayingSnapshot);
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _sleepDeadline = null;
  }

  bool _advancingFromCompletion = false;

  Future<void> _handleParagraphComplete() async {
    if (!_isPlaying || _advancingFromCompletion) return;
    if (_lastCompletedSessionId == _playSessionId) return;
    _lastCompletedSessionId = _playSessionId;
    _advancingFromCompletion = true;
    try {
      if (_currentIndex + 1 < _readableBlocks.length) {
        await playAt(_currentIndex + 1, fromCompletion: true);
        return;
      }
      if (_sleepTimerMode == SleepTimerMode.endOfChapter) {
        _sleepTimerMode = SleepTimerMode.off;
        _isPlaying = false;
        _clearWordHighlight();
        _syncBackground();
        notifyListeners();
        return;
      }
      if (autoAdvanceChapter && onChapterComplete != null) {
        final advanced = await onChapterComplete!();
        if (advanced) return;
      }
      // Đã đọc hết toàn bộ sách
      _isPlaying = false;
      _clearWordHighlight();
      _syncBackground();
      notifyListeners();
    } finally {
      _advancingFromCompletion = false;
    }
  }

  @override
  void dispose() {
    _cancelSleepTimer();
    _stopWordTimer();
    _backgroundBridge.onMediaAction = null;
    _backgroundBridge.stop();
    _engine.dispose();
    super.dispose();
  }
}
