import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'tts_engine.dart';

/// Danh sách giọng đọc **Miền Nam Việt Nam** dựng sẵn trong VieNeu-TTS v3 Turbo.
@immutable
class SouthernVoiceOption {
  const SouthernVoiceOption({
    required this.id,
    required this.gender,
    this.note,
  });

  final String id;
  final String gender;
  final String? note;

  String get displayLabel =>
      note == null ? '$id ($gender · Miền Nam)' : '$id ($gender · $note)';
}

abstract final class VieNeuSouthernVoices {
  static const String defaultVoiceId = 'Thục Đoan';

  static const List<SouthernVoiceOption> all = [
    SouthernVoiceOption(id: 'Thục Đoan', gender: 'Nữ', note: 'Miền Nam · Mặc định'),
    SouthernVoiceOption(id: 'Thùy Dung', gender: 'Nữ', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Thái Sơn', gender: 'Nam'),
    SouthernVoiceOption(id: 'Minh Triết', gender: 'Nam'),
    SouthernVoiceOption(id: 'Mỹ Duyên', gender: 'Nữ'),
    SouthernVoiceOption(id: 'Đức Trí', gender: 'Nam'),
    SouthernVoiceOption(id: 'Kim Thanh', gender: 'Nữ'),
    SouthernVoiceOption(id: 'Adam', gender: 'Nam'),
  ];

  /// Chuyển tên giọng tiếng Việt (vd: "Thục Đoan") thành tên thư mục an toàn ("thuc_doan").
  static String slugForVoice(String voiceId) {
    const replacements = {
      'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
      'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
      'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
      'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
      'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
      'đ': 'd',
    };
    final lower = voiceId.trim().toLowerCase();
    final buffer = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      buffer.write(replacements[ch] ?? ch);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }
}

/// Bộ đọc **không phụ thuộc thiết bị** dùng máy chủ VieNeu-TTS (Neu-TTS) giọng Miền Nam.
///
/// Gửi văn bản đến `POST {serverUrl}/v1/audio/speech` (chuẩn OpenAI) và phát âm thanh
/// trực tiếp bằng `audioplayers` kèm bộ nhớ đệm (cache) để phát lại tức thì.
class NeuTtsEngine implements TtsEngine {
  NeuTtsEngine({
    required this.serverUrl,
    this.voiceId = VieNeuSouthernVoices.defaultVoiceId,
    http.Client? httpClient,
    AudioPlayer? audioPlayer,
  }) : _httpClient = httpClient ?? http.Client(),
       _player = audioPlayer;

  String serverUrl;
  String voiceId;

  final http.Client _httpClient;
  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  final Map<String, Uint8List> _audioCache = {};
  bool _initialized = false;

  @override
  TtsProviderType get providerType => TtsProviderType.neuTts;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  AudioPlayer _ensurePlayer() {
    _player ??= AudioPlayer();
    return _player!;
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    final player = _ensurePlayer();
    _completeSub = player.onPlayerComplete.listen((_) {
      onParagraphComplete?.call();
    });
    _initialized = true;
  }

  /// Ghép URL endpoint chuẩn `/v1/audio/speech`.
  Uri? buildSpeechUri() {
    final trimmed = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse('$trimmed/v1/audio/speech');
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return null;
    }
    return uri;
  }

  Future<Uint8List> synthesizeBytes(
    String text, {
    required double speed,
  }) async {
    final cacheKey = '${voiceId.trim()}|${text.trim()}';
    final cached = _audioCache[cacheKey];
    if (cached != null) return cached;

    final uri = buildSpeechUri();
    if (uri == null) {
      throw const FormatException(
        'Chưa cấu hình địa chỉ máy chủ VieNeu-TTS. '
        'Vào Cộng đồng → Cá nhân để nhập URL máy chủ giọng Miền Nam.',
      );
    }

    final response = await _httpClient
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': 'vieneu-tts-v3-turbo',
            'input': text,
            'voice': voiceId,
            'speed': speed.clamp(0.5, 2.0),
            'response_format': 'wav',
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'Máy chủ VieNeu-TTS trả lỗi (${response.statusCode}).',
      );
    }

    final bytes = response.bodyBytes;
    if (_audioCache.length >= 24) {
      _audioCache.remove(_audioCache.keys.first);
    }
    _audioCache[cacheKey] = bytes;
    return bytes;
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    try {
      await initialize();
      final bytes = await synthesizeBytes(text, speed: speed);
      final player = _ensurePlayer();
      await player.stop();
      await player.setPlaybackRate(speed.clamp(0.5, 2.0));
      await player.play(BytesSource(bytes));
    } catch (e) {
      onError?.call(e.toString().replaceFirst('FormatException: ', ''));
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (!_initialized || _player == null) return;
    await _player!.setPlaybackRate(speed.clamp(0.5, 2.0));
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    await _completeSub?.cancel();
    await _player?.dispose();
    _httpClient.close();
  }
}
