import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bundled_audio_tts_engine.dart';
import 'device_tts_engine.dart';
import 'neu_tts_engine.dart';
import 'tts_engine.dart';

/// Lưu cấu hình giọng đọc tiếng Việt toàn ứng dụng:
/// - Mặc định: **Giọng Miền Nam VieNeu (Thục Đoan)** — ưu tiên audio nhúng sẵn offline,
///   sách tự nhập sẽ dùng VieNeu Cloud miễn phí (có lưu đệm), cuối cùng mới dùng giọng thiết bị.
/// - Có thể chuyển sang **Máy chủ VieNeu riêng** hoặc **Giọng thiết bị**.
class TtsSettingsStore extends ChangeNotifier {
  static const _providerKey = 'tts_provider_v1';
  static const _voiceKey = 'tts_southern_voice_v1';
  static const _serverUrlKey = 'tts_vieneu_server_url_v1';
  static const _apiKeyKey = 'tts_vieneu_api_key_v1';
  static const _deviceVoiceKey = 'tts_device_voice_v1';

  TtsProviderType _provider = TtsProviderType.bundledOffline;
  String _voiceId = VieNeuSouthernVoices.defaultVoiceId;
  String _serverUrl = '';
  String _apiKey = '';
  String _deviceVoiceName = '';

  TtsProviderType get provider => _provider;
  String get voiceId => _voiceId;
  String get serverUrl => _serverUrl;
  String get apiKey => _apiKey;
  String get deviceVoiceName => _deviceVoiceName;

  /// Nhãn ngắn hiển thị trên thanh dưới cùng, vd: "Thục Đoan · Miền Nam".
  String get shortLabel => _provider == TtsProviderType.device
      ? (_deviceVoiceName.isEmpty ? 'Giọng máy' : 'Giọng máy · $_deviceVoiceName')
      : '$_voiceId · Miền Nam';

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
    _apiKey = prefs.getString(_apiKeyKey) ?? '';
    _deviceVoiceName = prefs.getString(_deviceVoiceKey) ?? '';
    notifyListeners();
  }

  Future<void> update({
    TtsProviderType? provider,
    String? voiceId,
    String? serverUrl,
    String? apiKey,
    String? deviceVoiceName,
  }) async {
    if (provider != null) _provider = provider;
    if (voiceId != null && voiceId.trim().isNotEmpty) {
      _voiceId = voiceId.trim();
    }
    if (serverUrl != null) _serverUrl = serverUrl.trim();
    if (apiKey != null) _apiKey = apiKey.trim();
    if (deviceVoiceName != null) _deviceVoiceName = deviceVoiceName.trim();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_providerKey, _provider.name);
    await prefs.setString(_voiceKey, _voiceId);
    await prefs.setString(_serverUrlKey, _serverUrl);
    await prefs.setString(_apiKeyKey, _apiKey);
    await prefs.setString(_deviceVoiceKey, _deviceVoiceName);
  }

  DeviceTtsEngine _device() => DeviceTtsEngine(preferredVoiceName: _deviceVoiceName);

  NeuTtsEngine _vieneu() => NeuTtsEngine(
    serverUrl: _serverUrl,
    voiceId: _voiceId,
    apiKey: _apiKey,
    fallbackEngine: _device(),
  );

  /// Tạo đúng TtsEngine theo lựa chọn hiện tại của người dùng.
  TtsEngine buildEngine({String bookId = ''}) {
    switch (_provider) {
      case TtsProviderType.bundledOffline:
        return BundledAudioTtsEngine(
          bookId: bookId,
          voiceId: _voiceId,
          fallbackEngine: _vieneu(),
        );
      case TtsProviderType.neuTts:
        return _vieneu();
      case TtsProviderType.device:
      case TtsProviderType.googleCloud:
      case TtsProviderType.fptAi:
      case TtsProviderType.elevenLabs:
        return _device();
    }
  }
}
