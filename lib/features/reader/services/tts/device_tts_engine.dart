import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_engine.dart';

/// Bộ đọc mặc định sử dụng giọng nói tiếng Việt (vi-VN) có sẵn trên thiết bị.
class DeviceTtsEngine implements WordProgressTtsEngine {
  DeviceTtsEngine() : _tts = FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;

  @override
  TtsProviderType get providerType => TtsProviderType.device;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _tts.setLanguage('vi-VN');
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.5);
      _tts.setCompletionHandler(() => onParagraphComplete?.call());
      _tts.setErrorHandler((msg) => onError?.call(msg.toString()));
      _tts.setProgressHandler((text, start, end, word) {
        onWordProgress?.call(start, end);
      });
      _initialized = true;
    } catch (e) {
      onError?.call('Thiết bị chưa hỗ trợ giọng đọc tiếng Việt: $e');
    }
  }

  double _mapRate(double speed) {
    // flutter_tts sử dụng thang chuẩn hóa quanh 0.5 cho tốc độ 1.0x trên mobile.
    return (speed * 0.5).clamp(0.25, 1.0);
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    await initialize();
    await _tts.setSpeechRate(_mapRate(speed));
    await _tts.speak(text);
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (!_initialized) return;
    await _tts.setSpeechRate(_mapRate(speed));
  }

  @override
  Future<void> pause() async {
    await _tts.pause();
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }

  @override
  Future<void> dispose() async {
    await _tts.stop();
  }
}
