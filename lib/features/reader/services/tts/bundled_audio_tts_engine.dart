import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'neu_tts_engine.dart';
import 'tts_engine.dart';

/// Bộ đọc **không qua máy chủ & không phụ thuộc thiết bị**:
/// Phát trực tiếp các file audio (MP3/WAV) giọng nữ Miền Nam **VieNeu-TTS (Thục Đoan / Thùy Dung)**
/// đã được tạo sẵn một lần và nhúng trong `assets/audio/<bookId>/<voiceSlug>/manifest.json`
/// (hoặc dự phòng tại `assets/audio/<bookId>/manifest.json`).
///
/// Ưu điểm:
/// - 100% offline, không cần server, không cần Internet.
/// - Mọi điện thoại Android & iOS nghe đúng một giọng Miền Nam tự nhiên.
/// - Nhẹ pin, phát tức thì.
class BundledAudioTtsEngine
    implements PrefetchTtsEngine, VolumeTtsEngine, WordProgressTtsEngine {
  BundledAudioTtsEngine({
    required this.bookId,
    this.voiceId = VieNeuSouthernVoices.defaultVoiceId,
    this.fallbackEngine,
    AudioPlayer? audioPlayer,
  }) : _player = audioPlayer;

  final String bookId;

  /// Tên giọng VieNeu-TTS đang chọn (mặc định: "Thục Đoan").
  final String voiceId;

  /// Bộ đọc dự phòng nếu cuốn sách này chưa được tạo sẵn file audio.
  final TtsEngine? fallbackEngine;

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  Map<String, String> _textToAsset = {};
  String? _loadedVoice;
  String? _loadedManifestPath;
  bool _initialized = false;
  bool _playerConfigured = false;
  bool _hasManifest = false;
  bool _playingBundledAsset = false;
  bool _stopped = false;
  bool _ignoreCompleteEvents = false;

  @override
  TtsProviderType get providerType => TtsProviderType.bundledOffline;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  bool get hasBundledAudio => _hasManifest && _textToAsset.isNotEmpty;

  String? get loadedVoice => _loadedVoice;

  String? get loadedManifestPath => _loadedManifestPath;

  /// Thứ tự đường dẫn manifest ưu tiên theo giọng đang chọn.
  List<String> manifestCandidates() {
    final slug = VieNeuSouthernVoices.slugForVoice(voiceId);
    return [
      if (slug.isNotEmpty) 'assets/audio/$bookId/$slug/manifest.json',
      'assets/audio/$bookId/manifest.json',
    ];
  }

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

  /// Tải manifest ánh xạ nội dung đoạn văn -> đường dẫn file audio trong assets.
  Future<void> loadManifest() async {
    for (final manifestPath in manifestCandidates()) {
      try {
        final raw = await rootBundle.loadString(manifestPath);
        loadManifestFromJson(raw, manifestPath: manifestPath);
        if (_hasManifest) return;
      } catch (_) {
        // Thử đường dẫn dự phòng tiếp theo.
      }
    }
    _hasManifest = false;
    _loadedVoice = null;
    _loadedManifestPath = null;
    _textToAsset = {};
  }

  /// Cho phép kiểm thử trực tiếp mà không phụ thuộc rootBundle.
  @visibleForTesting
  void loadManifestFromJson(String jsonString, {String? manifestPath}) {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final items = decoded['segments'] as Map<String, dynamic>? ?? const {};
    _textToAsset = items.map(
      (key, value) => MapEntry(_normalizeText(key), value.toString()),
    );
    _loadedVoice = decoded['voice']?.toString() ?? voiceId;
    _loadedManifestPath = manifestPath;
    _hasManifest = _textToAsset.isNotEmpty;
  }

  String _normalizeText(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  String? assetPathForText(String text) {
    return _textToAsset[_normalizeText(text)];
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

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    await loadManifest();
    final player = _ensurePlayer();
    await _configurePlayer(player);
    _completeSub = player.onPlayerComplete.listen((_) {
      if (_ignoreCompleteEvents || _stopped || !_playingBundledAsset) return;
      onParagraphComplete?.call();
    });
    final fb = fallbackEngine;
    if (fb != null) {
      fb.onParagraphComplete = () {
        if (!_stopped) onParagraphComplete?.call();
      };
      fb.onError = (msg) => onError?.call(msg);
      if (fb is WordProgressTtsEngine) {
        fb.onWordProgress = (s, e) => onWordProgress?.call(s, e);
      }
      await fb.initialize();
    }
    _initialized = true;
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    _stopped = false;
    await initialize();
    final asset = assetPathForText(text);
    if (asset != null) {
      final player = _ensurePlayer();
      await _configurePlayer(player);
      await _stopPlayerQuietly();
      // AudioPlayer AssetSource tự thêm tiền tố 'assets/'.
      final relative = asset.startsWith('assets/')
          ? asset.substring('assets/'.length)
          : asset;
      try {
        _playingBundledAsset = true;
        await player.play(AssetSource(relative));
        try {
          await player.setPlaybackRate(speed.clamp(0.5, 2.0));
        } catch (_) {}
        return;
      } catch (_) {
        _playingBundledAsset = false;
      }
    }

    _playingBundledAsset = false;
    if (fallbackEngine != null) {
      await fallbackEngine!.speak(text, speed: speed);
      return;
    }

    onError?.call(
      'Chưa có file audio giọng "$voiceId" cho sách này. '
      'Hãy chạy `scripts/tao_giong_thuc_doan.sh` (VieNeu-TTS) để tạo file offline nhúng vào app.',
    );
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (!_initialized) return;
    if (_playingBundledAsset && !_stopped) {
      try {
        await _player?.setPlaybackRate(speed.clamp(0.5, 2.0));
      } catch (_) {}
    } else {
      await fallbackEngine?.setSpeed(speed);
    }
  }

  @override
  Future<void> pause() async {
    _stopped = true;
    if (_playingBundledAsset) {
      try {
        await _player?.pause();
      } catch (_) {}
    } else {
      await fallbackEngine?.pause();
    }
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    _playingBundledAsset = false;
    await _stopPlayerQuietly();
    await fallbackEngine?.stop();
  }

  @override
  Future<void> prefetch(String text, {required double speed}) async {
    if (assetPathForText(text) != null) return;
    final fb = fallbackEngine;
    if (fb is PrefetchTtsEngine) {
      await fb.prefetch(text, speed: speed);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_playingBundledAsset) {
      try {
        await _player?.setVolume(volume.clamp(0.0, 1.0));
      } catch (_) {}
    }
    final fb = fallbackEngine;
    if (fb is VolumeTtsEngine) {
      await fb.setVolume(volume);
    }
  }

  @override
  Future<void> dispose() async {
    _stopped = true;
    await _completeSub?.cancel();
    await _player?.dispose();
    await fallbackEngine?.dispose();
  }
}
