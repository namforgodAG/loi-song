import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_engine.dart';

/// Một giọng tiếng Việt cài sẵn trên điện thoại.
@immutable
class DeviceVoice {
  const DeviceVoice({required this.name, required this.locale});

  final String name;
  final String locale;

  /// Đoán giọng có phải Miền Nam / giọng nữ hay không qua tên giọng của hệ điều hành.
  bool get looksSouthern {
    final n = name.toLowerCase();
    return n.contains('south') ||
        n.contains('nam') ||
        n.contains('hcm') ||
        n.contains('saigon') ||
        n.contains('vi-vn-x-gft') ||
        n.contains('linh') ||
        n.contains('an-');
  }

  Map<String, String> toMap() => {'name': name, 'locale': locale};
}

/// Bộ đọc dùng giọng tiếng Việt (vi-VN) có sẵn trên thiết bị.
/// Tự ưu tiên giọng người dùng đã chọn, sau đó tới giọng có dấu hiệu Miền Nam.
class DeviceTtsEngine implements WordProgressTtsEngine {
  DeviceTtsEngine({this.preferredVoiceName = ''}) : _tts = FlutterTts();

  final FlutterTts _tts;
  String preferredVoiceName;
  bool _initialized = false;

  @override
  TtsProviderType get providerType => TtsProviderType.device;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  /// Liệt kê tất cả giọng tiếng Việt cài trên máy.
  static Future<List<DeviceVoice>> listVietnameseVoices() async {
    try {
      final raw = await FlutterTts().getVoices;
      if (raw is! List) return const [];
      final voices = <DeviceVoice>[];
      for (final v in raw) {
        if (v is Map) {
          final name = (v['name'] ?? '').toString();
          final locale = (v['locale'] ?? '').toString();
          if (locale.toLowerCase().startsWith('vi') ||
              name.toLowerCase().startsWith('vi')) {
            voices.add(DeviceVoice(name: name, locale: locale));
          }
        }
      }
      voices.sort((a, b) {
        if (a.looksSouthern == b.looksSouthern) return a.name.compareTo(b.name);
        return a.looksSouthern ? -1 : 1;
      });
      return voices;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _applyBestVoice() async {
    final voices = await listVietnameseVoices();
    if (voices.isEmpty) return;
    DeviceVoice? pick;
    if (preferredVoiceName.isNotEmpty) {
      for (final v in voices) {
        if (v.name == preferredVoiceName) pick = v;
      }
    }
    pick ??= voices.first;
    try {
      await _tts.setVoice(pick.toMap());
    } catch (_) {}
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _tts.setLanguage('vi-VN');
      await _applyBestVoice();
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
