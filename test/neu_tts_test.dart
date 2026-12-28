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

  test('BundledAudioTtsEngine ánh xạ chính xác đoạn văn sang file audio offline', () {
    final engine = BundledAudioTtsEngine(bookId: 'b1');
    engine.loadManifestFromJson(
      jsonEncode({
        'book_id': 'b1',
        'voice': 'Thùy Dung',
        'segments': {
          'Bình an thật đến từ Chúa.': 'assets/audio/b1/seg_001.wav',
        },
      }),
    );

    expect(engine.hasBundledAudio, isTrue);
    expect(
      engine.assetPathForText('Bình an thật  đến từ Chúa.'),
      'assets/audio/b1/seg_001.wav',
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
      voiceId: 'Thùy Dung',
      httpClient: mockClient,
    );

    final bytes1 = await engine.synthesizeBytes('Xin chào bình an', speed: 1.0);
    final bytes2 = await engine.synthesizeBytes('Xin chào bình an', speed: 1.25);

    expect(bytes1, [1, 2, 3, 4]);
    expect(bytes2, [1, 2, 3, 4]);
    expect(callCount, 1);
    expect(lastPayload?['voice'], 'Thùy Dung');
    expect(lastPayload?['model'], 'vieneu-tts-v3-turbo');

    await engine.dispose();
  });

  test('TtsSettingsStore mặc định nhúng sẵn không server và lưu cấu hình', () async {
    final store = TtsSettingsStore();
    await store.initialize();

    expect(store.provider, TtsProviderType.bundledOffline);
    expect(store.voiceId, 'Thùy Dung');

    await store.update(
      provider: TtsProviderType.neuTts,
      voiceId: 'Thái Sơn',
      serverUrl: 'https://tts.hoithanh.vn',
    );

    final reloaded = TtsSettingsStore();
    await reloaded.initialize();
    expect(reloaded.provider, TtsProviderType.neuTts);
    expect(reloaded.voiceId, 'Thái Sơn');
    expect(reloaded.serverUrl, 'https://tts.hoithanh.vn');

    store.dispose();
    reloaded.dispose();
  });
}
