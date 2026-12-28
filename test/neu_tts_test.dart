import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loi_song/features/reader/services/tts/bundled_audio_tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/neu_tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('BundledAudioTtsEngine ưu tiên manifest theo giọng nữ Miền Nam Thục Đoan', () {
    expect(VieNeuSouthernVoices.defaultVoiceId, 'Thục Đoan');
    expect(VieNeuSouthernVoices.slugForVoice('Thục Đoan'), 'thuc_doan');
    expect(VieNeuSouthernVoices.slugForVoice('Thùy Dung'), 'thuy_dung');

    final engine = BundledAudioTtsEngine(bookId: 'b1', voiceId: 'Thục Đoan');
    expect(engine.manifestCandidates(), [
      'assets/audio/b1/thuc_doan/manifest.json',
      'assets/audio/b1/manifest.json',
    ]);
    engine.loadManifestFromJson(
      jsonEncode({
        'book_id': 'b1',
        'voice': 'Thục Đoan',
        'segments': {
          'Bình an thật đến từ Chúa.': 'assets/audio/b1/thuc_doan/seg_001.wav',
        },
      }),
      manifestPath: 'assets/audio/b1/thuc_doan/manifest.json',
    );

    expect(engine.hasBundledAudio, isTrue);
    expect(engine.loadedVoice, 'Thục Đoan');
    expect(
      engine.assetPathForText('Bình an thật  đến từ Chúa.'),
      'assets/audio/b1/thuc_doan/seg_001.wav',
    );
    expect(engine.assetPathForText('Đoạn chưa có audio'), isNull);
  });

  test('NeuTtsEngine gửi đúng giọng Miền Nam, endpoint và lưu cache', () async {
    var callCount = 0;
    Map<String, dynamic>? lastPayload;

    final mockClient = MockClient((request) async {
      callCount++;
      expect(request.url.toString(), 'https://tts.hoithanh.vn/v1/audio/speech');
      lastPayload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
    });

    final engine = NeuTtsEngine(
      serverUrl: 'https://tts.hoithanh.vn/',
      voiceId: 'Thục Đoan',
      httpClient: mockClient,
    );

    final bytes1 = await engine.synthesizeBytes('Xin chào bình an', speed: 1.0);
    final bytes2 = await engine.synthesizeBytes('Xin chào bình an', speed: 1.25);

    expect(bytes1, [1, 2, 3, 4]);
    expect(bytes2, [1, 2, 3, 4]);
    expect(callCount, 1);
    expect(lastPayload?['voice'], 'Thục Đoan');
    expect(lastPayload?['model'], 'vieneu-tts-v3-turbo');

    await engine.dispose();
  });

  test('TtsSettingsStore mặc định nhúng sẵn Thục Đoan không server và lưu cấu hình', () async {
    final store = TtsSettingsStore();
    await store.initialize();

    expect(store.provider, TtsProviderType.bundledOffline);
    expect(store.voiceId, 'Thục Đoan');

    await store.update(
      provider: TtsProviderType.neuTts,
      voiceId: 'Thùy Dung',
      serverUrl: 'https://tts.hoithanh.vn',
    );

    final reloaded = TtsSettingsStore();
    await reloaded.initialize();
    expect(reloaded.provider, TtsProviderType.neuTts);
    expect(reloaded.voiceId, 'Thùy Dung');
    expect(reloaded.serverUrl, 'https://tts.hoithanh.vn');

    store.dispose();
    reloaded.dispose();
  });
}
