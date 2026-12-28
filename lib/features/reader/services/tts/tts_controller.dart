import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/epub_document.dart';
import 'tts_engine.dart';

/// Điều phối toàn bộ trạng thái nghe sách tiếng Việt:
/// - Phát / Tạm dừng / Tua tới & lùi theo từng đoạn văn.
/// - Tốc độ đọc (0.75x - 2.0x).
/// - Hẹn giờ tắt (15p / 30p / hết chương).
/// - Báo cho màn hình Reader biết đoạn nào đang được đọc để tô sáng & cuộn theo.
class TtsController extends ChangeNotifier {
  TtsController({required TtsEngine engine}) : _engine = engine {
    _engine.onParagraphComplete = _handleParagraphComplete;
    _engine.onError = (message) {
      _lastError = message;
      _isPlaying = false;
      notifyListeners();
    };
  }

  static const List<double> speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  final TtsEngine _engine;

  List<EpubBlock> _readableBlocks = [];
  int _currentIndex = -1;
  bool _isPlaying = false;
  bool _isVisible = false;
  double _speed = 1.0;
  SleepTimerMode _sleepTimerMode = SleepTimerMode.off;
  Timer? _sleepTimer;
  DateTime? _sleepDeadline;
  String? _lastError;

  ValueChanged<String>? onActiveBlockChanged;

  bool get isPlaying => _isPlaying;
  bool get isVisible => _isVisible;
  double get speed => _speed;
  SleepTimerMode get sleepTimerMode => _sleepTimerMode;
  TtsProviderType get providerType => _engine.providerType;
  String? get lastError => _lastError;

  int get currentIndex => _currentIndex;
  int get totalBlocks => _readableBlocks.length;

  String? get activeBlockId {
    if (_currentIndex < 0 || _currentIndex >= _readableBlocks.length) {
      return null;
    }
    return _readableBlocks[_currentIndex].id;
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
    final block = _readableBlocks[_currentIndex];
    onActiveBlockChanged?.call(block.id);
    notifyListeners();

    await _engine.stop();
    await _engine.speak(block.plainText, speed: _speed);
  }

  Future<void> pause() async {
    _isPlaying = false;
    notifyListeners();
    await _engine.pause();
  }

  Future<void> stopAndHide() async {
    _isPlaying = false;
    _isVisible = false;
    _currentIndex = -1;
    _cancelSleepTimer();
    notifyListeners();
    await _engine.stop();
  }

  Future<void> nextParagraph() async {
    if (_readableBlocks.isEmpty) return;
    if (_currentIndex + 1 < _readableBlocks.length) {
      await playAt(_currentIndex + 1);
    } else {
      _isPlaying = false;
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
      if (_sleepTimerMode == SleepTimerMode.endOfChapter) {
        _sleepTimerMode = SleepTimerMode.off;
      }
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _cancelSleepTimer();
    _engine.dispose();
    super.dispose();
  }
}
