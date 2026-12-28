import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bundled_audio_tts_engine.dart';
import 'device_tts_engine.dart';
import 'neu_tts_engine.dart';
import 'tts_engine.dart';

/// Lưu cấu hình giọng đọc tiếng Việt toàn ứng dụng:
/// - Mặc định: **Giọng Miền Nam nhúng sẵn (Không server)** — 100% offline.
/// - Có thể chuyển sang **VieNeu-TTS (Qua máy chủ)** hoặc **Giọng thiết bị**.
class TtsSettingsStore extends ChangeNotifier {
  static const _providerKey = 'tts_provider_v1';
  static const _voiceKey = 'tts_southern_voice_v1';
  static const _serverUrlKey = 'tts_vieneu_server_url_v1';

  TtsProviderType _provider = TtsProviderType.bundledOffline;
  String _voiceId = VieNeuSouthernVoices.defaultVoiceId;
  String _serverUrl = '';

  TtsProviderType get provider => _provider;
  String get voiceId => _voiceId;
  String get serverUrl => _serverUrl;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final rawProvider = prefs.getString(_providerKey);
    if (rawProvider != null) {
      _provider = TtsProviderType.values.firstWhere(
        (e) => e.name == rawProvider,
        orElse: () => TtsProviderType.bundledOffline,
      );
    }
    _voiceId = prefs.getString(_voiceKey) ?? VieNeuSouthernVoices.defaultVoiceId;
    _serverUrl = prefs.getString(_serverUrlKey) ?? '';
    notifyListeners();
  }

  Future<void> update({
    TtsProviderType? provider,
    String? voiceId,
    String? serverUrl,
  }) async {
    if (provider != null) _provider = provider;
    if (voiceId != null && voiceId.trim().isNotEmpty) {
      _voiceId = voiceId.trim();
    }
    if (serverUrl != null) _serverUrl = serverUrl.trim();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_providerKey, _provider.name);
    await prefs.setString(_voiceKey, _voiceId);
    await prefs.setString(_serverUrlKey, _serverUrl);
  }

  /// Tạo đúng TtsEngine theo lựa chọn hiện tại của người dùng.
  TtsEngine buildEngine({String bookId = ''}) {
    switch (_provider) {
      case TtsProviderType.bundledOffline:
        return BundledAudioTtsEngine(
          bookId: bookId,
          voiceId: _voiceId,
          fallbackEngine: DeviceTtsEngine(),
        );
      case TtsProviderType.neuTts:
        return NeuTtsEngine(serverUrl: _serverUrl, voiceId: _voiceId);
      case TtsProviderType.device:
      case TtsProviderType.googleCloud:
      case TtsProviderType.fptAi:
      case TtsProviderType.elevenLabs:
        return DeviceTtsEngine();
    }
  }
}
