import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'tts_engine.dart';

/// Bộ đọc **không qua máy chủ & không phụ thuộc thiết bị**:
/// Phát trực tiếp các file audio (MP3/WAV) giọng Miền Nam **VieNeu-TTS (Thùy Dung)**
/// đã được tạo sẵn một lần và nhúng trong `assets/audio/<bookId>/manifest.json`.
///
/// Ưu điểm:
/// - 100% offline, không cần server, không cần Internet.
/// - Mọi điện thoại Android & iOS nghe đúng một giọng Miền Nam tự nhiên.
/// - Nhẹ pin, phát tức thì.
class BundledAudioTtsEngine implements TtsEngine {
  BundledAudioTtsEngine({
    required this.bookId,
    this.fallbackEngine,
    AudioPlayer? audioPlayer,
  }) : _player = audioPlayer;

  final String bookId;

  /// Bộ đọc dự phòng nếu cuốn sách này chưa được tạo sẵn file audio.
  final TtsEngine? fallbackEngine;

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  Map<String, String> _textToAsset = {};
  bool _initialized = false;
  bool _hasManifest = false;

  @override
  TtsProviderType get providerType => TtsProviderType.bundledOffline;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  bool get hasBundledAudio => _hasManifest && _textToAsset.isNotEmpty;

  AudioPlayer _ensurePlayer() {
    _player ??= AudioPlayer();
    return _player!;
  }

  /// Tải manifest ánh xạ nội dung đoạn văn -> đường dẫn file audio trong assets.
  Future<void> loadManifest() async {
    final manifestPath = 'assets/audio/$bookId/manifest.json';
    try {
      final raw = await rootBundle.loadString(manifestPath);
      loadManifestFromJson(raw);
    } catch (_) {
      _hasManifest = false;
      _textToAsset = {};
    }
  }

  /// Cho phép kiểm thử trực tiếp mà không phụ thuộc rootBundle.
  @visibleForTesting
  void loadManifestFromJson(String jsonString) {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final items = decoded['segments'] as Map<String, dynamic>? ?? const {};
    _textToAsset = items.map(
      (key, value) => MapEntry(_normalizeText(key), value.toString()),
    );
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
      'Chưa có file audio giọng Miền Nam cho sách này. '
      'Hãy chạy script `scripts/generate_vieneu_audio.py` để tạo file offline nhúng vào app.',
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
  Future<void> dispose() async {
    await _completeSub?.cancel();
    await _player?.dispose();
    await fallbackEngine?.dispose();
  }
}
