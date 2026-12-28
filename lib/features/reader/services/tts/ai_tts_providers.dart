import 'package:flutter/foundation.dart';

import 'tts_engine.dart';

/// Khung kết nối sẵn cho các giọng đọc AI tiếng Việt chất lượng cao trong tương lai.
///
/// Để kích hoạt một nhà cung cấp thật (Google Cloud TTS / FPT.AI / ElevenLabs):
/// 1. Tạo endpoint proxy trên backend của hội thánh (giữ bí mật API key an toàn).
/// 2. Gọi API trả về file âm thanh MP3/OGG và phát bằng audio player.
/// 3. Truyền instance vào `ReaderScreen(ttsEngine: ...)` — giao diện giữ nguyên 100%.
abstract class CloudAiTtsEngineBase implements TtsEngine {
  CloudAiTtsEngineBase({this.endpointUrl});

  final String? endpointUrl;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required double speed}) async {
    onError?.call(
      '${providerType.label} đã sẵn sàng kiến trúc. '
      'Hãy kết nối API backend ở giai đoạn triển khai để kích hoạt giọng AI này.',
    );
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class GoogleCloudTtsEngine extends CloudAiTtsEngineBase {
  GoogleCloudTtsEngine({super.endpointUrl});

  @override
  TtsProviderType get providerType => TtsProviderType.googleCloud;
}

class FptAiTtsEngine extends CloudAiTtsEngineBase {
  FptAiTtsEngine({super.endpointUrl});

  @override
  TtsProviderType get providerType => TtsProviderType.fptAi;
}

class ElevenLabsTtsEngine extends CloudAiTtsEngineBase {
  ElevenLabsTtsEngine({super.endpointUrl});

  @override
  TtsProviderType get providerType => TtsProviderType.elevenLabs;
}
