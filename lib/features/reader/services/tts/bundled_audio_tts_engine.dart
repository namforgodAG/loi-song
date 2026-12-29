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
class BundledAudioTtsEngine implements PrefetchTtsEngine, VolumeTtsEngine {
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
  bool _hasManifest = false;

  @override
  TtsProviderType get providerType => TtsProviderType.bundledOffline;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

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

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    await loadManifest();
    final player = _ensurePlayer();
    _completeSub = player.onPlayerComplete.listen((_) {
      onParagraphComplete?.call();
    });
    if (fallbackEngine != null) {
      fallbackEngine!.onParagraphComplete = () => onParagraphComplete?.call();
      fallbackEngine!.onError = (msg) => onError?.call(msg);
      await fallbackEngine!.initialize();
    }
    _initialized = true;
  }

  @override
  Future<void> speak(String text, {required double speed}) async {
    await initialize();
    final asset = assetPathForText(text);
    if (asset != null) {
      final player = _ensurePlayer();
      await player.stop();
      await player.setPlaybackRate(speed.clamp(0.5, 2.0));
      // AudioPlayer AssetSource tự thêm tiền tố 'assets/'.
      final relative = asset.startsWith('assets/')
          ? asset.substring('assets/'.length)
          : asset;
      await player.play(AssetSource(relative));
      return;
    }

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
    await _player?.setPlaybackRate(speed.clamp(0.5, 2.0));
    await fallbackEngine?.setSpeed(speed);
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
    await fallbackEngine?.pause();
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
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
    await _player?.setVolume(volume.clamp(0.0, 1.0));
    final fb = fallbackEngine;
    if (fb is VolumeTtsEngine) {
      await fb.setVolume(volume);
    }
  }

  @override
  Future<void> dispose() async {
    await _completeSub?.cancel();
    await _player?.dispose();
    await fallbackEngine?.dispose();
  }
}
