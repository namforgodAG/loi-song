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
    _engine.onParagraphComplete = _handleParagraphComplete;
    _engine.onError = (message) {
      _lastError = message;
      _isPlaying = false;
      _stopWordTimer();
      _syncBackground();
      notifyListeners();
    };
    if (_engine is WordProgressTtsEngine) {
      _engine.onWordProgress = _handleNativeWordProgress;
    }
  }

  static const List<double> speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  final TtsEngine _engine;
  final BackgroundAudioBridge _backgroundBridge;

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
  DateTime? _sleepDeadline;
  String? _lastError;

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

  void setChapterBlocks(List<EpubBlock> blocks) {
    final filtered = blocks
        .where(
          (b) => b.type != EpubBlockType.image && b.plainText.isNotEmpty,
        )
        .toList();
    _readableBlocks = filtered;
    if (_currentIndex >= filtered.length) {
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

  Future<void> playAt(int index) async {
    if (_readableBlocks.isEmpty) return;
    final safeIndex = index.clamp(0, _readableBlocks.length - 1);
    _currentIndex = safeIndex;
    _isVisible = true;
    _isPlaying = true;
    _lastError = null;
    _receivedNativeWordEvent = false;
    final block = _readableBlocks[_currentIndex];
    final normalized = BibleReferenceTtsNormalizer.normalizeWithSpans(
      block.plainText,
    );
    _normalized = normalized;
    _startWordTracker(normalized);
    onActiveBlockChanged?.call(block.id);
    _syncBackground();
    notifyListeners();

    await _engine.stop();
    await _engine.speak(normalized.spokenText, speed: _speed);
  }

  Future<void> pause() async {
    _isPlaying = false;
    _stopWordTimer();
    _syncBackground();
    notifyListeners();
    await _engine.pause();
  }

  Future<void> stopAndHide() async {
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
      _sleepTimer = Timer(duration, () {
        _sleepTimerMode = SleepTimerMode.off;
        _sleepDeadline = null;
        pause();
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
    _activeWordStart = mapped.$1;
    _activeWordEnd = mapped.$2;
    _syncBackground();
    notifyListeners();
  }

  void _startWordTracker(NormalizedTtsResult normalized) {
    _stopWordTimer();
    final matches = RegExp(r'\S+').allMatches(normalized.spokenText);
    _wordSpans = matches
        .map((m) => normalized.mapToDisplayRange(m.start, m.end))
        .toList();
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
  }

  void _syncBackground() {
    _backgroundBridge.sync(nowPlayingSnapshot);
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepDeadline = null;
  }

  void _handleParagraphComplete() {
    if (!_isPlaying) return;
    if (_currentIndex + 1 < _readableBlocks.length) {
      playAt(_currentIndex + 1);
    } else {
      // Đã đọc hết chương
      _isPlaying = false;
      _clearWordHighlight();
      if (_sleepTimerMode == SleepTimerMode.endOfChapter) {
        _sleepTimerMode = SleepTimerMode.off;
      }
      _syncBackground();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _cancelSleepTimer();
    _stopWordTimer();
    _backgroundBridge.stop();
    _engine.dispose();
    super.dispose();
  }
}
