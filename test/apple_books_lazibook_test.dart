import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/data/state/community_store.dart';
import 'package:loi_song/data/state/library_store.dart';
import 'package:loi_song/features/offline/offline_library_service.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/models/reader_settings.dart';
import 'package:loi_song/features/reader/services/epub_paginator.dart';
import 'package:loi_song/features/reader/services/tts/global_audio_store.dart';
import 'package:loi_song/features/reader/services/tts/tts_controller.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:loi_song/features/reader/widgets/global_mini_player.dart';
import 'package:loi_song/features/shell/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLazibookEngine implements PrefetchTtsEngine, VolumeTtsEngine {
  final List<String> spoken = [];
  final List<String> prefetched = [];
  final List<double> volumes = [];

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsProviderType get providerType => TtsProviderType.bundledOffline;

  void simulateComplete() => onParagraphComplete?.call();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required double speed}) async {
    spoken.add(text);
  }

  @override
  Future<void> prefetch(String text, {required double speed}) async {
    prefetched.add(text);
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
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

EpubDocument _sampleTwoChapterDoc() {
  return const EpubDocument(
    title: 'Sách Thử Nghiệm Apple Books & Lazibook',
    author: 'Thiên Thư',
    chapters: [
      EpubChapter(
        index: 0,
        title: 'Chương 1: Khởi đầu',
        href: 'ch1.xhtml',
        blocks: [
          EpubBlock(
            id: 'c1_p1',
            type: EpubBlockType.paragraph,
            runs: [InlineSpanRun(text: 'Đoạn một của chương một.')],
          ),
          EpubBlock(
            id: 'c1_p2',
            type: EpubBlockType.paragraph,
            runs: [InlineSpanRun(text: 'Đoạn hai của chương một.')],
          ),
        ],
      ),
      EpubChapter(
        index: 1,
        title: 'Chương 2: Tiếp nối',
        href: 'ch2.xhtml',
        blocks: [
          EpubBlock(
            id: 'c2_p1',
            type: EpubBlockType.paragraph,
            runs: [InlineSpanRun(text: 'Đoạn mở đầu chương hai.')],
          ),
        ],
      ),
    ],
  );
}

Book _sampleBook() {
  return const Book(
    id: 'test_apple_lazi',
    title: 'Sống Theo Lời',
    author: 'Thiên Thư',
    category: 'Tĩnh nguyện',
    description: 'Sách kiểm thử tích hợp kiểu Apple Books & Lazibook.',
    totalChapters: 2,
    currentChapter: 1,
    progress: 0.2,
    coverStartColor: Color(0xFF1D4E4F),
    coverEndColor: Color(0xFF337C7D),
    sampleParagraphs: ['Đoạn mẫu.'],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Apple Books–style EpubPaginator', () {
    test('keep-with-next ngăn tiêu đề đứng lẻ cuối trang', () {
      const settings = ReaderSettings(
        fontSize: 18,
        lineHeight: 1.6,
        pageMargin: 0.5,
      );
      final bodyText = List.filled(
        26,
        'Ân điển và bình an luôn hiện diện trong đời sống mỗi ngày.',
      ).join(' ');

      final doc = EpubDocument(
        title: 'Kiểm thử keep-with-next',
        author: 'Thiên Thư',
        chapters: [
          EpubChapter(
            index: 0,
            title: 'Chương 1',
            href: 'ch1.xhtml',
            blocks: [
              EpubBlock(
                id: 'p1',
                type: EpubBlockType.paragraph,
                runs: [InlineSpanRun(text: bodyText)],
              ),
              const EpubBlock(
                id: 'h_orphan_candidate',
                type: EpubBlockType.heading,
                runs: [
                  InlineSpanRun(text: 'Mục lớn không được tách khỏi đoạn sau'),
                ],
              ),
              const EpubBlock(
                id: 'p_after_h',
                type: EpubBlockType.paragraph,
                runs: [
                  InlineSpanRun(
                    text: 'Đoạn nội dung phải đi cùng tiêu đề ở đầu trang kế.',
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final pages = EpubPaginator.paginate(
        document: doc,
        width: 390,
        height: 640,
        settings: settings,
      );

      expect(pages.length, greaterThanOrEqualTo(2));
      for (var i = 0; i < pages.length - 1; i++) {
        final lastBlock = pages[i].blocks.last;
        expect(
          lastBlock.type,
          isNot(EpubBlockType.heading),
          reason: 'Trang ${i + 1} không được để heading mồ côi cuối trang',
        );
      }
      final headingPage = pages.firstWhere(
        (p) => p.blocks.any((b) => b.id == 'h_orphan_candidate'),
      );
      expect(
        headingPage.blocks.any((b) => b.id == 'p_after_h'),
        isTrue,
        reason: 'Tiêu đề và đoạn liền sau phải cùng xuất hiện trên một trang',
      );
    });

    test('đoạn văn quá dài được tách theo ranh giới câu tiếng Việt', () {
      final veryLong = List.filled(
        35,
        'Đức Chúa Trời yêu thương thế gian đến nỗi đã ban Con Một của Ngài.',
      ).join(' ');
      final doc = EpubDocument(
        title: 'Đoạn dài',
        author: 'Thiên Thư',
        chapters: [
          EpubChapter(
            index: 0,
            title: 'Chương 1',
            href: 'ch1.xhtml',
            blocks: [
              EpubBlock(
                id: 'long_p',
                type: EpubBlockType.paragraph,
                runs: [InlineSpanRun(text: veryLong)],
              ),
            ],
          ),
        ],
      );

      final pages = EpubPaginator.paginate(
        document: doc,
        width: 390,
        height: 620,
        settings: const ReaderSettings(fontSize: 19, pageMargin: 0.6),
      );

      expect(pages.length, greaterThan(1));
      for (final page in pages) {
        final text = page.blocks.map((b) => b.plainText).join(' ').trim();
        expect(text.endsWith('.'), isTrue);
      }
    });

    test('tăng cỡ chữ hoặc lề làm tăng số trang linh hoạt', () {
      final text = List.filled(
        28,
        'Sự khôn ngoan thật bắt đầu từ lòng kính sợ Chúa.',
      ).join(' ');
      final doc = EpubDocument(
        title: 'Linh hoạt',
        author: 'Thiên Thư',
        chapters: [
          EpubChapter(
            index: 0,
            title: 'Chương 1',
            href: 'ch1.xhtml',
            blocks: [
              EpubBlock(
                id: 'p1',
                type: EpubBlockType.paragraph,
                runs: [InlineSpanRun(text: text)],
              ),
            ],
          ),
        ],
      );

      final smallFontPages = EpubPaginator.paginate(
        document: doc,
        width: 400,
        height: 700,
        settings: const ReaderSettings(fontSize: 15, pageMargin: 0.2),
      );
      final largeFontPages = EpubPaginator.paginate(
        document: doc,
        width: 400,
        height: 700,
        settings: const ReaderSettings(fontSize: 22, pageMargin: 0.8),
      );

      expect(largeFontPages.length, greaterThan(smallFontPages.length));
    });
  });

  group('Lazibook–style TtsController', () {
    test(
      'playBlockById, prefetch đoạn kế và dải tốc độ/hẹn giờ mở rộng hoạt động đúng',
      () async {
        final engine = _FakeLazibookEngine();
        final ctrl = TtsController(engine: engine);
        final doc = _sampleTwoChapterDoc();
        ctrl.setChapterBlocks(doc.chapters[0].blocks);

        expect(TtsController.speedOptions, containsAll([0.5, 1.0, 1.75, 2.5]));
        expect(SleepTimerMode.min45.duration, const Duration(minutes: 45));
        expect(SleepTimerMode.min60.duration, const Duration(minutes: 60));

        await ctrl.playBlockById('c1_p1');
        expect(ctrl.activeBlockId, 'c1_p1');
        expect(engine.spoken.last, 'Đoạn một của chương một.');
        expect(engine.prefetched, contains('Đoạn hai của chương một.'));
        expect(engine.volumes.last, 1.0);

        await ctrl.playBlockById('c1_p2');
        expect(ctrl.activeBlockId, 'c1_p2');
        expect(engine.spoken.last, 'Đoạn hai của chương một.');

        ctrl.dispose();
      },
    );

    test('tự động chuyển chương qua onChapterComplete khi đọc xong', () async {
      final engine = _FakeLazibookEngine();
      final ctrl = TtsController(engine: engine);
      final doc = _sampleTwoChapterDoc();
      ctrl.setChapterBlocks(doc.chapters[0].blocks);

      var advancedCount = 0;
      ctrl.onChapterComplete = () async {
        advancedCount++;
        ctrl.setChapterBlocks(doc.chapters[1].blocks);
        await ctrl.playAt(0);
        return true;
      };

      await ctrl.playAt(1);
      engine.simulateComplete();
      await Future<void>.delayed(Duration.zero);

      expect(advancedCount, 1);
      expect(ctrl.activeBlockId, 'c2_p1');

      ctrl.dispose();
    });
  });

  group('GlobalAudioStore & GlobalMiniPlayer trong MainShell', () {
    testWidgets(
      'giữ phát xuyên tab, tự chuyển chương và điều khiển Play/Pause/Next/Đóng',
      (tester) async {
        final ttsSettings = TtsSettingsStore();
        final audioStore = GlobalAudioStore(ttsSettingsStore: ttsSettings);
        final communityStore = CommunityStore();
        final libraryStore = LibraryStore();
        final offlineService = OfflineLibraryService();
        final fakeEngine = _FakeLazibookEngine();
        final doc = _sampleTwoChapterDoc();
        final book = _sampleBook();

        final ctrl = audioStore.attachSession(
          book: book,
          document: doc,
          chapterIndex: 0,
          overrideEngine: fakeEngine,
          overrideVoiceName: 'Thục Đoan',
        );
        await ctrl.playAt(0);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.fromMode(ReadingThemeMode.light),
            home: MainShell(
              currentThemeMode: ReadingThemeMode.light,
              onThemeModeChanged: (_) {},
              communityStore: communityStore,
              libraryStore: libraryStore,
              offlineService: offlineService,
              ttsSettingsStore: ttsSettings,
              globalAudioStore: audioStore,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(GlobalMiniPlayer), findsOneWidget);
        expect(find.text('Chương 1: Khởi đầu'), findsOneWidget);

        // Chuyển sang tab Cộng đồng — Mini-Player vẫn hiển thị liên tục!
        await tester.tap(find.text('Cộng đồng'));
        await tester.pumpAndSettle();
        expect(find.text('Chương 1: Khởi đầu'), findsOneWidget);

        // Bấm Tạm dừng
        await tester.tap(find.byTooltip('Tạm dừng'));
        await tester.pumpAndSettle();
        expect(ctrl.isPlaying, isFalse);

        // Bấm Phát tiếp rồi bấm Đoạn sau -> tự chuyển sang Chương 2 khi hết Chương 1
        await tester.tap(find.byTooltip('Phát tiếp'));
        await tester.pumpAndSettle();
        expect(ctrl.isPlaying, isTrue);

        await tester.tap(find.byTooltip('Đoạn tiếp'));
        await tester.pumpAndSettle();
        expect(ctrl.activeBlockId, 'c1_p2');

        await tester.tap(find.byTooltip('Đoạn tiếp'));
        await tester.pumpAndSettle();
        expect(audioStore.activeChapterIndex, 1);
        expect(find.text('Chương 2: Tiếp nối'), findsOneWidget);

        // Bấm Đóng mini-player
        await tester.tap(find.byTooltip('Đóng trình nghe'));
        await tester.pumpAndSettle();
        expect(audioStore.hasActiveSession, isFalse);
        expect(find.text('Chương 2: Tiếp nối'), findsNothing);

        audioStore.dispose();
        ttsSettings.dispose();
        communityStore.dispose();
        libraryStore.dispose();
        offlineService.dispose();
      },
    );

    test(
      'playBlockById(charOffset) và playMatchingText đọc từ đúng chữ giữa đoạn và giữ offset bôi đen chuẩn',
      () async {
        final engine = _FakeLazibookEngine();
        final ctrl = TtsController(engine: engine);
        const fullText = 'Xin chào anh chị em trong hội thánh hôm nay.';
        ctrl.setChapterBlocks(const [
          EpubBlock(
            id: 'p_long',
            type: EpubBlockType.paragraph,
            runs: [InlineSpanRun(text: fullText)],
          ),
        ]);

        final startIdx = fullText.indexOf('trong');
        await ctrl.playBlockById('p_long', charOffset: startIdx);
        expect(engine.spoken.last, 'trong hội thánh hôm nay.');
        final range = ctrl.activeWordRange;
        expect(range, isNotNull);
        expect(fullText.substring(range!.$1, range.$2), 'trong');

        // Thử playMatchingText với khoảng trắng khác nhau
        final ok = await ctrl.playMatchingText(
          'Xin   chào anh chị em trong hội thánh hôm nay.',
          charOffset: fullText.indexOf('hôm'),
        );
        expect(ok, isTrue);
        expect(engine.spoken.last, 'hôm nay.');
        final r2 = ctrl.activeWordRange;
        expect(r2, isNotNull);
        expect(fullText.substring(r2!.$1, r2.$2), 'hôm');

        ctrl.dispose();
      },
    );

    test(
      'GlobalAudioStore tự bỏ qua chương trống/chỉ có ảnh để nghe xuyên suốt cả quyển sách',
      () async {
        final ttsSettings = TtsSettingsStore();
        final audioStore = GlobalAudioStore(ttsSettingsStore: ttsSettings);
        final fakeEngine = _FakeLazibookEngine();
        const doc = EpubDocument(
          title: 'Sách 3 chương có trang trắng',
          author: 'Thiên Thư',
          chapters: [
            EpubChapter(
              index: 0,
              title: 'Chương 1',
              href: 'c1.xhtml',
              blocks: [
                EpubBlock(
                  id: 'b1',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: 'Nội dung chương một.')],
                ),
              ],
            ),
            EpubChapter(
              index: 1,
              title: 'Trang minh hoạ',
              href: 'c2.xhtml',
              blocks: [
                EpubBlock(id: 'img1', type: EpubBlockType.image),
              ],
            ),
            EpubChapter(
              index: 2,
              title: 'Chương 3',
              href: 'c3.xhtml',
              blocks: [
                EpubBlock(
                  id: 'b3',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: 'Nội dung chương ba.')],
                ),
              ],
            ),
          ],
        );

        final ctrl = audioStore.attachSession(
          book: _sampleBook(),
          document: doc,
          chapterIndex: 0,
          overrideEngine: fakeEngine,
        );
        await ctrl.playAt(0);
        fakeEngine.simulateComplete();
        await Future<void>.delayed(Duration.zero);

        expect(audioStore.activeChapterIndex, 2);
        expect(ctrl.activeBlockId, 'b3');
        expect(fakeEngine.spoken.last, 'Nội dung chương ba.');

        audioStore.dispose();
        ttsSettings.dispose();
      },
    );
  });
}
