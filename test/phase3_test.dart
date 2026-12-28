import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/data/mock/cross_references_data.dart';
import 'package:loi_song/features/reader/models/cross_reference.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/services/tts/tts_controller.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';

class _FakeTtsEngine implements TtsEngine {
  @override
  TtsProviderType get providerType => TtsProviderType.device;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  final List<String> spokenTexts = [];
  double lastSpeed = 1.0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required double speed}) async {
    spokenTexts.add(text);
    lastSpeed = speed;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeed(double speed) async {
    lastSpeed = speed;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  test('TtsController phát, tua đoạn, đổi tốc độ và hẹn giờ đúng', () async {
    final engine = _FakeTtsEngine();
    final controller = TtsController(engine: engine);

    controller.setChapterBlocks([
      const EpubBlock(
        id: 'b0',
        type: EpubBlockType.heading,
        runs: [InlineSpanRun(text: 'Chương 1')],
      ),
      const EpubBlock(
        id: 'b1',
        type: EpubBlockType.paragraph,
        runs: [InlineSpanRun(text: 'Đoạn thứ nhất.')],
      ),
      const EpubBlock(
        id: 'b2',
        type: EpubBlockType.paragraph,
        runs: [InlineSpanRun(text: 'Đoạn thứ hai.')],
      ),
    ]);

    await controller.openAndTogglePlay();
    expect(controller.isPlaying, isTrue);
    expect(controller.activeBlockId, 'b0');

    await controller.nextParagraph();
    expect(controller.activeBlockId, 'b1');

    await controller.setSpeed(1.5);
    expect(controller.speed, 1.5);
    expect(engine.lastSpeed, 1.5);

    controller.setSleepTimer(SleepTimerMode.min15);
    expect(controller.sleepTimerMode, SleepTimerMode.min15);

    controller.dispose();
  });

  test('CrossReferencesData nhận diện đúng sách khác và liên kết Internet', () {
    final matches = CrossReferencesData.matchInText(
      'Hãy nhớ Thi Thiên 23:1–2 và bình an thật trong Ma-thi-ơ 11:28.',
    );
    expect(matches.any((r) => r.type == CrossReferenceType.book), isTrue);
    expect(matches.any((r) => r.type == CrossReferenceType.web), isTrue);
  });
}
