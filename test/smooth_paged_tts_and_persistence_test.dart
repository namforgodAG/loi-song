import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/data/state/library_store.dart';
import 'package:loi_song/features/library/services/book_importer.dart';
import 'package:loi_song/features/library/services/library_persistence_service.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/models/reader_settings.dart';
import 'package:loi_song/features/reader/reader_screen.dart';
import 'package:loi_song/features/reader/services/epub_paginator.dart';
import 'package:loi_song/features/reader/services/epub_parser.dart';
import 'package:loi_song/features/reader/services/reader_storage.dart';
import 'package:loi_song/features/reader/services/tts/device_tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/global_audio_store.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:loi_song/features/reader/widgets/original_document_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingTtsEngine implements WordProgressTtsEngine {
  final List<String> calls = [];
  final List<String> spokenTexts = [];

  @override
  TtsProviderType get providerType => TtsProviderType.device;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required double speed}) async {
    calls.add('speak');
    spokenTexts.add(text);
  }

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> dispose() async {}
}

Uint8List _buildSampleEpubBytes({
  required String title,
  required String author,
}) {
  final archive = Archive();
  void addText(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addText('mimetype', 'application/epub+zip');
  addText(
    'META-INF/container.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
  );
  addText(
    'OEBPS/content.opf',
    '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="uid">urn:uuid:persist-test-1</dc:identifier>
    <dc:title>$title</dc:title>
    <dc:creator>$author</dc:creator>
    <dc:language>vi</dc:language>
  </metadata>
  <manifest>
    <item id="c1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>''',
  );
  addText(
    'OEBPS/ch1.xhtml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
<head><title>Chương 1</title></head>
<body>
  <h1>Chương 1: Khởi Đầu</h1>
  <p>Đoạn mở đầu ngay sau tiêu đề không thụt lề.</p>
  <p>* * *</p>
  <p>Đoạn thứ hai có chữ <b>in đậm</b> và <i>in nghiêng</i> rõ ràng.</p>
</body>
</html>''',
  );
  addText(
    'OEBPS/ch2.xhtml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
<head><title>Chương 2</title></head>
<body>
  <h1>Chương 2: Tiếp Nối</h1>
  <p>Nội dung chương hai đọc xuyên suốt không bị ngắt quãng.</p>
</body>
</html>''',
  );

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. Lưu trữ vĩnh viễn sách người dùng thêm vào app', () {
    late Directory tempDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('thien_thu_lib_test_');
      EpubParser.evictCache();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'Sách EPUB, sách nhập tay, ảnh bìa, tiến độ đọc và sách mặc định đã xoá đều giữ nguyên sau khi tắt/mở lại app',
      () async {
        final defaultBook = const Book(
          id: 'default_1',
          title: 'Sách Mặc Định 1',
          author: 'Tác giả A',
          category: 'Đời sống',
          description: 'Mô tả',
          totalChapters: 2,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: Color(0xFF3F5E4D),
          coverEndColor: Color(0xFF24382D),
          sampleParagraphs: ['Đoạn mẫu'],
        );
        final defaultBookToRemove = const Book(
          id: 'default_2',
          title: 'Sách Mặc Định 2',
          author: 'Tác giả B',
          category: 'Thần học',
          description: 'Mô tả 2',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: Color(0xFF5C4B66),
          coverEndColor: Color(0xFF33293A),
          sampleParagraphs: ['Đoạn mẫu 2'],
        );

        // Phiên 1: người dùng nhập 1 file EPUB + ảnh bìa, nhập tay 1 sách TXT, đọc tới chương 2 và xoá 1 sách mặc định
        final store1 = LibraryStore(
          initialBooks: [defaultBook, defaultBookToRemove],
          persistence: LibraryPersistenceService(
            overrideRootDirPath: tempDir.path,
          ),
        );
        await store1.initialize();

        final epubBytes = _buildSampleEpubBytes(
          title: 'Sách Thần Học Nhập Vào',
          author: 'Mục Sư Nguyễn Văn A',
        );
        final fakeCover = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3, 4]);
        final importedEpub = BookImporter.importFromBytes(
          bytes: epubBytes,
          fileName: 'than_hoc.epub',
          category: 'Thần học',
          source: BookImportSource.device,
          overrideCoverBytes: fakeCover,
        );
        await store1.addBookAndPersist(importedEpub);

        final manualBook = await store1.importBookAndPersist(
          title: 'Suy Gẫm Buổi Sáng',
          author: 'Ban Cầu Nguyện',
          category: 'Đời sống',
          contentText: 'Câu gốc buổi sáng.\nLời cầu nguyện bình an.',
        );

        await ReaderStorage.savePosition(
          importedEpub.id,
          const ReadingPosition(chapterIndex: 1, blockIndex: 0, progress: 1.0),
        );
        store1.updateReadingProgress(
          importedEpub.id,
          currentChapter: 2,
          progress: 1.0,
        );
        store1.removeBook(defaultBookToRemove.id);
        await store1.flushPersistence();

        // Phiên 2: tắt app hoàn toàn và tạo mới LibraryStore từ ổ đĩa
        final store2 = LibraryStore(
          initialBooks: [defaultBook, defaultBookToRemove],
          persistence: LibraryPersistenceService(
            overrideRootDirPath: tempDir.path,
          ),
        );
        await store2.initialize();

        expect(
          store2.books.map((b) => b.id).toList(),
          equals([manualBook.id, importedEpub.id, defaultBook.id]),
        );
        expect(store2.findById(defaultBookToRemove.id), isNull);

        final restoredEpub = store2.findById(importedEpub.id)!;
        expect(restoredEpub.title, 'Sách Thần Học Nhập Vào');
        expect(restoredEpub.author, 'Mục Sư Nguyễn Văn A');
        expect(restoredEpub.totalChapters, 2);
        expect(restoredEpub.currentChapter, 2);
        expect(restoredEpub.progress, 1.0);
        expect(restoredEpub.epubBytes, isNotNull);
        expect(restoredEpub.epubBytes!.length, epubBytes.length);
        expect(restoredEpub.coverImageBytes, equals(fakeCover));

        // Mở đọc lại từ byte EPUB đã khôi phục phải đầy đủ 2 chương
        final reparsed = EpubParser.parseBytes(restoredEpub.epubBytes!);
        expect(reparsed.chapters.length, 2);

        // Xoá sách đã nhập phải xoá luôn thư mục tệp trên ổ đĩa
        store2.removeBook(importedEpub.id);
        await store2.flushPersistence();

        final store3 = LibraryStore(
          initialBooks: [defaultBook, defaultBookToRemove],
          persistence: LibraryPersistenceService(
            overrideRootDirPath: tempDir.path,
          ),
        );
        await store3.initialize();
        expect(store3.findById(importedEpub.id), isNull);
        expect(store3.findById(manualBook.id), isNotNull);
      },
    );
  });

  group('2. Nghe liên tục xuyên suốt các đoạn & tự chuyển chương', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'Bỏ qua dòng ngăn cách (* * *, ---), không gọi stop() chèn trước speak() khi tự qua đoạn, chống trùng sự kiện hoàn tất và tự đọc xuyên qua nhiều chương',
      () async {
        final engine = _RecordingTtsEngine();
        final ttsSettings = TtsSettingsStore();
        final globalAudio = GlobalAudioStore(ttsSettingsStore: ttsSettings);

        final doc = const EpubDocument(
          title: 'Hành Trình Đức Tin',
          author: 'Hội Thánh',
          chapters: [
            EpubChapter(
              index: 0,
              title: 'Chương 1',
              href: 'c1.xhtml',
              blocks: [
                EpubBlock(
                  id: 'c1_b0',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: 'Câu đầu tiên của chương một.')],
                ),
                EpubBlock(
                  id: 'c1_divider',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: '* * *')],
                ),
                EpubBlock(
                  id: 'c1_dash',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: '— — —')],
                ),
                EpubBlock(
                  id: 'c1_b1',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: 'Đọc I Các Vua 3:5-7 thật rõ.')],
                ),
              ],
            ),
            EpubChapter(
              index: 1,
              title: 'Trang Ngăn Cách',
              href: 'divider.xhtml',
              blocks: [
                EpubBlock(
                  id: 'c_empty_sym',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: '❦ ❦ ❦')],
                ),
              ],
            ),
            EpubChapter(
              index: 2,
              title: 'Chương 2',
              href: 'c2.xhtml',
              blocks: [
                EpubBlock(
                  id: 'c2_b0',
                  type: EpubBlockType.paragraph,
                  runs: [InlineSpanRun(text: 'Đã tự động qua chương hai mượt mà.')],
                ),
              ],
            ),
          ],
        );

        const book = Book(
          id: 'b_audio_test',
          title: 'Hành Trình Đức Tin',
          author: 'Hội Thánh',
          category: 'Đời sống',
          description: '',
          totalChapters: 3,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: Color(0xFF3F5E4D),
          coverEndColor: Color(0xFF24382D),
          sampleParagraphs: ['Mẫu'],
        );

        final ctrl = globalAudio.attachSession(
          book: book,
          document: doc,
          chapterIndex: 0,
          overrideEngine: engine,
        );

        // Chỉ giữ 2 đoạn thực sự đọc được ở Chương 1 (loại bỏ `* * *` và `— — —`)
        expect(ctrl.totalBlocks, 2);

        await ctrl.playAt(0);
        expect(engine.calls, equals(['stop', 'speak']));
        expect(engine.spokenTexts.last, contains('Câu đầu tiên'));

        // Mô phỏng engine bắn trùng 2 lần liên tiếp onParagraphComplete cho cùng 1 câu
        engine.onParagraphComplete?.call();
        engine.onParagraphComplete?.call();
        await Future<void>.delayed(Duration.zero);

        // Phải chuyển đúng sang đoạn 2 (I Các Vua -> Các Vua nhất) MÀ KHÔNG gọi `stop` chèn trước `speak`!
        expect(ctrl.currentIndex, 1);
        expect(engine.calls, equals(['stop', 'speak', 'speak']));
        expect(
          engine.spokenTexts.last,
          contains('Các Vua nhất đoạn ba câu năm đến bảy'),
        );

        // Kết thúc đoạn cuối Chương 1 -> tự bỏ qua chương chỉ có ký hiệu `❦` -> đọc tiếp Chương 2!
        engine.onParagraphComplete?.call();
        await Future<void>.delayed(const Duration(milliseconds: 10));

        expect(globalAudio.activeChapterIndex, 2);
        expect(ctrl.isPlaying, isTrue);
        expect(ctrl.currentIndex, 0);
        expect(
          engine.spokenTexts.last,
          contains('Đã tự động qua chương hai mượt mà'),
        );

        // Kết thúc câu cuối của toàn bộ sách -> dừng êm ái
        engine.onParagraphComplete?.call();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(ctrl.isPlaying, isFalse);

        globalAudio.dispose();
        ttsSettings.dispose();
      },
    );

    test(
      'DeviceTtsEngine.splitForUtterances tự chia đoạn văn siêu dài >2800 ký tự theo ranh giới câu',
      () {
        final sentence =
            'Lời Chúa là ngọn đèn cho chân tôi và ánh sáng cho đường lối tôi. ';
        final hugeParagraph = List.filled(80, sentence).join();
        expect(hugeParagraph.length, greaterThan(4500));

        final chunks = DeviceTtsEngine.splitForUtterances(hugeParagraph);
        expect(chunks.length, greaterThanOrEqualTo(2));
        for (final c in chunks) {
          expect(
            c.length,
            lessThanOrEqualTo(DeviceTtsEngine.maxCharsPerUtterance),
          );
          expect(c.endsWith('.'), isTrue);
        }
      },
    );
  });

  group('3. Dàn trang Lật trang đồng nhất với chế độ Cuộn (Gốc & Êm)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'OriginalDocumentView luôn chèn <meta name="viewport"> chuẩn di động kể cả khi EPUB đã có <head> và dựng khung <tt-pager>/<tt-columns> cô lập CSS',
      () {
        const rawEpubXhtml = '''<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>Chương 1</title>
  <meta name="viewport" content="width=1200, height=1600"/>
</head>
<body>
  <div class="chapter"><h1>Tiêu đề</h1><p>Nội dung chuẩn xác.</p></div>
</body>
</html>''';

        final injectedPaged = OriginalDocumentHtmlBuilder.buildInjectedHtml(
          raw: rawEpubXhtml,
          horizontalPadding: 22,
          topPadding: 84,
          bottomPadding: 132,
          isPaged: true,
        );

        expect(injectedPaged.startsWith('<?xml'), isFalse);
        expect(
          injectedPaged,
          contains('content="width=device-width, initial-scale=1.0'),
        );
        expect(injectedPaged, isNot(contains('width=1200')));
        expect(injectedPaged, contains('tt-pager#thien-thu-pager'));
        expect(injectedPaged, contains('tt-columns#thien-thu-columns'));
        expect(
          injectedPaged,
          contains('tt-columns#thien-thu-columns > div'),
        );
        expect(injectedPaged, contains('h1 + p'));
        expect(injectedPaged, contains('text-indent: 1.5em'));
      },
    );

    test(
      'EpubPaginator bảo toàn chữ in đậm, in nghiêng, chú thích và không thụt đầu dòng giả khi tách đoạn văn dài qua trang',
      () {
        final longRuns = <InlineSpanRun>[
          const InlineSpanRun(
            text:
                'Câu mở đầu có từ quan trọng được giữ nguyên khi phân trang. ',
          ),
          const InlineSpanRun(
            text: 'Cụm chữ in đậm đặc biệt',
            isBold: true,
          ),
          const InlineSpanRun(text: ' đi kèm chú thích số'),
          const InlineSpanRun(text: '[1]', footnoteId: 'fn1'),
          const InlineSpanRun(
            text:
                ' và tiếp tục kéo dài qua nhiều câu tiếng Việt để vượt ngưỡng một trang màn hình nhỏ. ',
          ),
          for (var i = 0; i < 12; i++)
            InlineSpanRun(
              text:
                  'Câu thứ ${i + 2} có chữ nghiêng sâu sắc giúp kiểm tra việc cắt trang chuẩn xác. ',
              isItalic: i.isEven,
            ),
        ];

        final doc = EpubDocument(
          title: 'Sách Kiểm Thử Dàn Trang',
          author: 'Thiên Thư',
          chapters: [
            EpubChapter(
              index: 0,
              title: 'Chương 1',
              href: 'c1.xhtml',
              blocks: [
                const EpubBlock(
                  id: 'b_head',
                  type: EpubBlockType.heading,
                  runs: [InlineSpanRun(text: 'Chương 1: Ánh Sáng')],
                ),
                EpubBlock(
                  id: 'b_long',
                  type: EpubBlockType.paragraph,
                  runs: longRuns,
                  footnotes: const [
                    InlineFootnote(
                      id: 'fn1',
                      marker: '[1]',
                      content: 'Nội dung chú thích một.',
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final pages = EpubPaginator.paginate(
          document: doc,
          width: 360,
          height: 540,
          settings: const ReaderSettings(
            fontSize: 20,
            layoutMode: ReaderLayoutMode.paged,
          ),
        );

        expect(pages.length, greaterThanOrEqualTo(2));
        final allSlicedBlocks = pages.expand((p) => p.blocks).toList();
        final paraSlices = allSlicedBlocks
            .where((b) => b.type == EpubBlockType.paragraph)
            .toList();

        expect(paraSlices.length, greaterThanOrEqualTo(2));
        // Mảnh đầu tiên đứng ngay sau heading -> prevBlockTypeOverride == heading (không thụt lề)
        expect(paraSlices.first.isContinuation, isFalse);
        expect(
          paraSlices.first.prevBlockTypeOverride,
          EpubBlockType.heading,
        );
        // Mảnh tiếp nối sang trang sau -> isContinuation == true (không thụt đầu dòng giả!) và canonicalId vẫn là 'b_long'
        expect(paraSlices[1].isContinuation, isTrue);
        expect(paraSlices[1].canonicalId, 'b_long');
        expect(paraSlices[1].sourceCharOffset, greaterThan(0));

        // Định dạng in đậm, in nghiêng và footnoteId vẫn còn nguyên vẹn sau khi tách trang!
        final allRunsAfterSplit = paraSlices.expand((b) => b.runs).toList();
        expect(allRunsAfterSplit.any((r) => r.isBold), isTrue);
        expect(allRunsAfterSplit.any((r) => r.isItalic), isTrue);
        expect(allRunsAfterSplit.any((r) => r.footnoteId == 'fn1'), isTrue);
      },
    );

    testWidgets(
      'Thanh dưới cùng làm nổi bật đúng nút Lật trang / Cuộn và bộ nhớ đệm LRU tái sử dụng tài liệu tức thì',
      (tester) async {
        final epubBytes = _buildSampleEpubBytes(
          title: 'Sách Mượt 60fps',
          author: 'Thiên Thư',
        );
        final cached1 = EpubParser.parseBytesCached(
          epubBytes,
          cacheKey: 'b_lru',
        );
        final cached2 = await EpubParser.parseBytesAsync(
          epubBytes,
          cacheKey: 'b_lru',
        );
        expect(identical(cached1, cached2), isTrue);

        final book = BookImporter.importFromBytes(
          bytes: epubBytes,
          fileName: 'muot.epub',
          category: 'Đời sống',
          source: BookImportSource.device,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.fromMode(ReadingThemeMode.sepia),
            home: ReaderScreen(
              book: book,
              currentThemeMode: ReadingThemeMode.sepia,
              onThemeModeChanged: (_) {},
              ttsEngine: _RecordingTtsEngine(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chương 1: Khởi Đầu'), findsWidgets);

        // Chuyển sang chế độ Lật trang từ thanh dưới cùng
        await tester.tap(find.text('Lật trang'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Trang 1/'), findsWidgets);
      },
    );
  });
}
