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

  /// Giới hạn an toàn dưới ngưỡng `TextToSpeech.getMaxSpeechInputLength()` (~4000 ký tự trên Android).
  static const int maxCharsPerUtterance = 2800;

  List<String> _pendingChunks = const [];
  int _chunkCursor = 0;
  int _chunkCharBase = 0;
  bool _stopped = false;

  /// Tách đoạn văn quá dài theo ranh giới câu để Android `TextToSpeech` không bao giờ bỏ rơi `onDone`.
  @visibleForTesting
  static List<String> splitForUtterances(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return const [];
    if (clean.length <= maxCharsPerUtterance) return [clean];

    final sentences = RegExp(r'[^.!?…;:\n]+[.!?…;:\n]*\s*').allMatches(clean);
    final chunks = <String>[];
    final buf = StringBuffer();
    for (final m in sentences) {
      final s = m.group(0)!;
      if (buf.isNotEmpty && buf.length + s.length > maxCharsPerUtterance) {
        final flushed = buf.toString().trim();
        if (flushed.isNotEmpty) chunks.add(flushed);
        buf.clear();
      }
      if (s.length > maxCharsPerUtterance) {
        var i = 0;
        while (i < s.length) {
          var end = (i + maxCharsPerUtterance).clamp(0, s.length);
          if (end < s.length) {
            final lastSpace = s.lastIndexOf(' ', end);
            if (lastSpace > i + 200) end = lastSpace;
          }
          final piece = s.substring(i, end).trim();
          if (piece.isNotEmpty) chunks.add(piece);
          i = end;
        }
      } else {
        buf.write(s);
      }
    }
    if (buf.isNotEmpty) {
      final tail = buf.toString().trim();
      if (tail.isNotEmpty) chunks.add(tail);
    }
    return chunks;
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      try {
        await _tts.awaitSpeakCompletion(false);
      } catch (_) {}
      try {
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          const [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      } catch (_) {}
      await _tts.setLanguage('vi-VN');
      await _applyBestVoice();
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.5);
      _tts.setCompletionHandler(_handleUtteranceCompleted);
      _tts.setErrorHandler((msg) => onError?.call(msg.toString()));
      _tts.setProgressHandler((text, start, end, word) {
        onWordProgress?.call(_chunkCharBase + start, _chunkCharBase + end);
      });
      _initialized = true;
    } catch (e) {
      onError?.call('Thiết bị chưa hỗ trợ giọng đọc tiếng Việt: $e');
    }
  }

  void _handleUtteranceCompleted() {
    if (_stopped) return;
    if (_chunkCursor + 1 < _pendingChunks.length) {
      _chunkCharBase += _pendingChunks[_chunkCursor].length + 1;
      _chunkCursor++;
      final nextChunk = _pendingChunks[_chunkCursor];
      _tts.speak(nextChunk);
      return;
    }
    _pendingChunks = const [];
    _chunkCursor = 0;
    _chunkCharBase = 0;
    onParagraphComplete?.call();
  }

  double _mapRate(double speed) {
    // flutter_tts sử dụng thang chuẩn hóa quanh 0.5 cho tốc độ 1.0x trên mobile.
    return (speed * 0.5).clamp(0.25, 1.0);
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    _stopped = false;
    await initialize();
    final chunks = splitForUtterances(text);
    if (chunks.isEmpty) {
      Future.microtask(() {
        if (!_stopped) onParagraphComplete?.call();
      });
      return;
    }
    _pendingChunks = chunks;
    _chunkCursor = 0;
    _chunkCharBase = 0;
    await _tts.setSpeechRate(_mapRate(speed));
    await _tts.speak(chunks.first);
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (!_initialized) return;
    await _tts.setSpeechRate(_mapRate(speed));
  }

  @override
  Future<void> pause() async {
    _stopped = true;
    _pendingChunks = const [];
    await _tts.pause();
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    _pendingChunks = const [];
    _chunkCursor = 0;
    _chunkCharBase = 0;
    await _tts.stop();
  }

  @override
  Future<void> dispose() async {
    _stopped = true;
    _pendingChunks = const [];
    await _tts.stop();
  }
}
