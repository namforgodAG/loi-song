import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'tts_engine.dart';

/// Một giọng đọc **Miền Nam Việt Nam** của VieNeu-TTS.
@immutable
class SouthernVoiceOption {
  const SouthernVoiceOption({
    required this.id,
    required this.gender,
    this.note,
  });

  /// Tên hiển thị tiếng Việt (vd: "Thục Đoan").
  final String id;
  final String gender;
  final String? note;

  /// Mã giọng trên VieNeu Cloud (vd: "thuc-doan").
  String get cloudSlug => VieNeuSouthernVoices.cloudSlugForVoice(id);

  String get displayLabel =>
      note == null ? '$id ($gender · Miền Nam)' : '$id ($gender · $note)';
}

abstract final class VieNeuSouthernVoices {
  static const String defaultVoiceId = 'Thục Đoan';

  /// Các giọng vùng `south` chính thức trên VieNeu (docs.vieneu.io).
  static const List<SouthernVoiceOption> all = [
    SouthernVoiceOption(id: 'Thục Đoan', gender: 'Nữ', note: 'Miền Nam · Mặc định'),
    SouthernVoiceOption(id: 'Nhật Thanh', gender: 'Nữ', note: 'Miền Nam · Sách nói'),
    SouthernVoiceOption(id: 'Ngọc Lan', gender: 'Nữ', note: 'Miền Nam · Kể chuyện'),
    SouthernVoiceOption(id: 'Thùy Dung', gender: 'Nữ', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Tưởng Vy', gender: 'Nữ', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Mỹ Duyên', gender: 'Nữ', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Hương Giang', gender: 'Nữ', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Sơn Tường', gender: 'Nam', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Đăng Quân', gender: 'Nam', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Thái Sơn', gender: 'Nam', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Minh Triết', gender: 'Nam', note: 'Miền Nam'),
    SouthernVoiceOption(id: 'Đức Trí', gender: 'Nam', note: 'Miền Nam'),
  ];

  static SouthernVoiceOption byId(String id) => all.firstWhere(
    (v) => v.id == id,
    orElse: () => all.first,
  );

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

  /// Mã giọng vùng `south` hợp lệ trên VieNeu Cloud v4 (`api.vieneu.io`).
  /// Các tên giọng v3 (như "Thục Đoan") tự ánh xạ sang giọng nữ/nam Miền Nam v4 tương ứng
  /// để phát ngay giọng Miền Nam thật mà không bao giờ lỗi 404 trên Cloud.
  static String cloudSlugForVoice(String voiceId) {
    const v4SouthernMap = {
      'Thục Đoan': 'nhat-thanh',
      'Nhật Thanh': 'nhat-thanh',
      'Ngọc Lan': 'ngoc-lan',
      'Thùy Dung': 'thuy-dung',
      'Tưởng Vy': 'tuong-vy',
      'Mỹ Duyên': 'my-duyen',
      'Hương Giang': 'huong-giang',
      'Sơn Tường': 'son-tuong',
      'Đăng Quân': 'dang-quan',
      'Thái Sơn': 'son-tuong',
      'Minh Triết': 'dang-quan',
      'Đức Trí': 'son-tuong',
    };
    final mapped = v4SouthernMap[voiceId.trim()];
    if (mapped != null) return mapped;
    return slugForVoice(voiceId).replaceAll('_', '-');
  }
}

/// Bộ đọc **giọng Miền Nam thật của VieNeu-TTS**, không phụ thuộc giọng cài trên điện thoại.
///
/// Hai chế độ:
/// 1. **VieNeu Cloud** (mặc định khi `serverUrl` trống): gọi
///    `POST https://api.vieneu.io/api/v1/free/audio/speech` (miễn phí, không cần tài khoản),
///    hoặc `https://api.vieneu.io/api/v1/audio/speech` nếu có `apiKey`.
///    Nếu máy chủ miễn phí trả `429`/`403` → **dừng gọi ngay** trong phiên (theo quy định VieNeu)
///    và chuyển êm sang `fallbackEngine`.
/// 2. **Máy chủ riêng** (`serverUrl`): `POST {serverUrl}/v1/audio/speech` (chuẩn OpenAI).
///
/// Mọi đoạn đã tổng hợp được lưu đệm → đọc lại không cần mạng.
class NeuTtsEngine
    implements PrefetchTtsEngine, VolumeTtsEngine, WordProgressTtsEngine {
  NeuTtsEngine({
    this.serverUrl = '',
    this.voiceId = VieNeuSouthernVoices.defaultVoiceId,
    this.apiKey = '',
    this.fallbackEngine,
    http.Client? httpClient,
    AudioPlayer? audioPlayer,
  }) : _httpClient = httpClient ?? http.Client(),
       _player = audioPlayer;

  static const String cloudFreeEndpoint =
      'https://api.vieneu.io/api/v1/free/audio/speech';
  static const String cloudKeyEndpoint =
      'https://api.vieneu.io/api/v1/audio/speech';

  /// Giới hạn ký tự mỗi yêu cầu của gói miễn phí.
  static const int maxCharsPerRequest = 900;

  /// Cờ toàn cục: đã bị giới hạn lượt miễn phí trong phiên → không gọi nữa.
  static bool freeQuotaBlocked = false;

  String serverUrl;
  String voiceId;
  String apiKey;
  final TtsEngine? fallbackEngine;

  final http.Client _httpClient;
  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  static final Map<String, Uint8List> _audioCache = {};
  bool _initialized = false;
  bool _playerConfigured = false;
  bool _usingFallback = false;
  bool _stopped = false;
  bool _ignoreCompleteEvents = false;
  int _speakToken = 0;
  List<Uint8List> _queue = [];
  double _speed = 1.0;

  bool get isCloudMode => serverUrl.trim().isEmpty;

  @override
  TtsProviderType get providerType => TtsProviderType.neuTts;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  AudioPlayer _ensurePlayer() {
    _player ??= AudioPlayer();
    return _player!;
  }

  Future<void> _configurePlayer(AudioPlayer player) async {
    if (_playerConfigured) return;
    _playerConfigured = true;
    try {
      await player.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}
    try {
      await player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {
              AVAudioSessionOptions.allowBluetooth,
              AVAudioSessionOptions.allowBluetoothA2DP,
            },
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    final player = _ensurePlayer();
    await _configurePlayer(player);
    _completeSub = player.onPlayerComplete.listen((_) {
      if (_ignoreCompleteEvents || _stopped || _usingFallback) return;
      _playNextInQueue();
    });
    final fb = fallbackEngine;
    if (fb != null) {
      fb.onParagraphComplete = () {
        if (!_stopped) onParagraphComplete?.call();
      };
      fb.onError = (m) => onError?.call(m);
      if (fb is WordProgressTtsEngine) {
        fb.onWordProgress = (s, e) => onWordProgress?.call(s, e);
      }
    }
    _initialized = true;
  }

  /// Ghép URL endpoint.
  Uri? buildSpeechUri() {
    if (isCloudMode) {
      return Uri.parse(apiKey.trim().isEmpty ? cloudFreeEndpoint : cloudKeyEndpoint);
    }
    final trimmed = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse('$trimmed/v1/audio/speech');
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return null;
    }
    return uri;
  }

  /// Chia đoạn dài thành các phần ≤ [maxCharsPerRequest] tại dấu kết câu.
  static List<String> splitForRequests(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return const [];
    if (clean.length <= maxCharsPerRequest) return [clean];
    final sentences = RegExp(r'[^.!?…;:]+[.!?…;:]*\s*').allMatches(clean);
    final chunks = <String>[];
    final buf = StringBuffer();
    for (final m in sentences) {
      final s = m.group(0)!;
      if (buf.length + s.length > maxCharsPerRequest && buf.isNotEmpty) {
        chunks.add(buf.toString().trim());
        buf.clear();
      }
      if (s.length > maxCharsPerRequest) {
        for (var i = 0; i < s.length; i += maxCharsPerRequest) {
          chunks.add(s.substring(i, (i + maxCharsPerRequest).clamp(0, s.length)).trim());
        }
      } else {
        buf.write(s);
      }
    }
    if (buf.isNotEmpty) chunks.add(buf.toString().trim());
    return chunks.where((c) => c.isNotEmpty).toList();
  }

  Future<Uint8List> synthesizeBytes(
    String text, {
    required double speed,
  }) async {
    final cacheKey = '${isCloudMode ? 'cloud' : serverUrl}|${voiceId.trim()}|${text.trim()}';
    final cached = _audioCache[cacheKey];
    if (cached != null) return cached;

    final uri = buildSpeechUri();
    if (uri == null) {
      throw const FormatException('Địa chỉ máy chủ VieNeu-TTS không hợp lệ.');
    }
    final useFree = isCloudMode && apiKey.trim().isEmpty;
    if (useFree && freeQuotaBlocked) {
      throw const FormatException(
        'Đã hết lượt giọng VieNeu miễn phí hôm nay — tạm dùng giọng thiết bị.',
      );
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (isCloudMode && apiKey.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${apiKey.trim()}';
    }
    final body = isCloudMode
        ? {
            'input': text,
            'voice': VieNeuSouthernVoices.cloudSlugForVoice(voiceId),
            'response_format': 'mp3',
            'speed': 1.0,
          }
        : {
            'model': 'vieneu-tts-v3-turbo',
            'input': text,
            'voice': voiceId,
            'speed': speed.clamp(0.5, 2.0),
            'response_format': 'wav',
          };

    final response = await _httpClient
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(Duration(seconds: useFree ? 10 : 20));

    if (useFree && (response.statusCode == 429 || response.statusCode == 403)) {
      freeQuotaBlocked = true;
      throw const FormatException(
        'VieNeu miễn phí đang giới hạn lượt — tạm dùng giọng thiết bị.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'Máy chủ VieNeu-TTS trả lỗi (${response.statusCode}).',
      );
    }

    final bytes = response.bodyBytes;
    if (_audioCache.length >= 120) {
      _audioCache.remove(_audioCache.keys.first);
    }
    _audioCache[cacheKey] = bytes;
    return bytes;
  }

  Future<void> _stopPlayerQuietly() async {
    final p = _player;
    if (p == null) return;
    _ignoreCompleteEvents = true;
    try {
      await p.stop();
    } catch (_) {
    } finally {
      _ignoreCompleteEvents = false;
    }
  }

  Future<void> _playNextInQueue() async {
    if (_stopped) return;
    if (_queue.isEmpty) {
      onParagraphComplete?.call();
      return;
    }
    final next = _queue.removeAt(0);
    final player = _ensurePlayer();
    await _configurePlayer(player);
    try {
      await player.play(
        BytesSource(
          next,
          mimeType: isCloudMode ? 'audio/mpeg' : 'audio/wav',
        ),
      );
      try {
        await player.setPlaybackRate(_speed.clamp(0.5, 2.0));
      } catch (_) {}
    } catch (_) {
      if (_stopped) return;
      if (_queue.isNotEmpty) {
        await _playNextInQueue();
      } else {
        onParagraphComplete?.call();
      }
    }
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    final token = ++_speakToken;
    _stopped = false;
    _speed = speed;
    await initialize();
    final parts = splitForRequests(text);
    if (parts.isEmpty) {
      Future.microtask(() {
        if (!_stopped && token == _speakToken) onParagraphComplete?.call();
      });
      return;
    }
    try {
      final audio = <Uint8List>[];
      for (final p in parts) {
        final chunkBytes = await synthesizeBytes(p, speed: speed);
        if (_stopped || token != _speakToken) return;
        audio.add(chunkBytes);
      }
      _usingFallback = false;
      await _stopPlayerQuietly();
      if (_stopped || token != _speakToken) return;
      _queue = audio;
      await _playNextInQueue();
    } catch (e) {
      if (_stopped || token != _speakToken) return;
      final msg = e.toString().replaceFirst('FormatException: ', '');
      if (fallbackEngine != null) {
        _usingFallback = true;
        await fallbackEngine!.initialize();
        if (_stopped || token != _speakToken) return;
        await fallbackEngine!.speak(text, speed: speed);
      } else {
        onError?.call(msg);
      }
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    if (_usingFallback) {
      await fallbackEngine?.setSpeed(speed);
      return;
    }
    if (!_initialized || _player == null || _stopped) return;
    try {
      await _player!.setPlaybackRate(speed.clamp(0.5, 2.0));
    } catch (_) {}
  }

  @override
  Future<void> pause() async {
    _stopped = true;
    try {
      await _player?.pause();
    } catch (_) {}
    if (_usingFallback) await fallbackEngine?.pause();
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    ++_speakToken;
    _queue = [];
    await _stopPlayerQuietly();
    await fallbackEngine?.stop();
  }

  @override
  Future<void> prefetch(String text, {required double speed}) async {
    final useFree = isCloudMode && apiKey.trim().isEmpty;
    if (useFree && freeQuotaBlocked) return;
    try {
      final parts = splitForRequests(text);
      if (parts.isNotEmpty) {
        await synthesizeBytes(parts.first, speed: speed);
      }
    } catch (_) {
      // Lỗi tải trước ngầm không bao giờ làm gián đoạn câu đang nghe.
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    if (!_initialized || _player == null) return;
    try {
      await _player!.setVolume(volume.clamp(0.0, 1.0));
    } catch (_) {}
    final fb = fallbackEngine;
    if (fb is VolumeTtsEngine) {
      await fb.setVolume(volume);
    }
  }

  @override
  Future<void> dispose() async {
    _stopped = true;
    ++_speakToken;
    await _completeSub?.cancel();
    await _player?.dispose();
    await fallbackEngine?.dispose();
    _httpClient.close();
  }
}
