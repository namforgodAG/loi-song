import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/default_bibles.dart';
import 'package:loi_song/data/mock/mock_data.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/services/tts/bible_reference_tts_normalizer.dart';
import 'package:loi_song/features/reader/services/tts/tts_controller.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';
import 'package:loi_song/features/reader/widgets/page_curl_view.dart';
import 'package:loi_song/features/reader/widgets/reader_toc_sheet.dart';
import 'package:loi_song/features/reader/widgets/transparent_footnote_dialog.dart';

class _CaptureTtsEngine implements WordProgressTtsEngine {
  String lastSpoken = '';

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
    lastSpoken = text;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  test('Có đầy đủ 66 sách Kinh Thánh (39 Cựu Ước + 27 Tân Ước)', () {
    expect(BibleReferenceTtsNormalizer.all66Books.length, 66);
    final nt = BibleReferenceTtsNormalizer.all66Books
        .where((b) => b.isNewTestament)
        .length;
    final ot = 66 - nt;
    expect(ot, 39);
    expect(nt, 27);
  });

  test('Chuẩn hóa đúng ví dụ Ma-thi-ơ 5:16-18 và nhiều dạng khác', () {
    expect(
      BibleReferenceTtsNormalizer.normalize('Ma-thi-ơ 5:16-18'),
      'Ma thi ơ đoạn năm câu mười sáu đến mười tám',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('1 Cô-rinh-tô 13:4-8'),
      'Cô rinh tô nhất đoạn mười ba câu bốn đến tám',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Thi Thiên 119:105'),
      'Thi Thiên đoạn một trăm mười chín câu một trăm lẻ năm',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Rô-ma 8:28, 38-39'),
      'Rô ma đoạn tám câu hai mươi tám, ba mươi tám đến ba mươi chín',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Sáng-thế Ký 1:1–2:3'),
      'Sáng thế Ký đoạn một câu một đến đoạn hai câu ba',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Khải-huyền 21:4'),
      'Khải huyền đoạn hai mươi mốt câu bốn',
    );
  });

  test('Mọi sách trong 66 sách đều được nhận diện và đọc đúng đoạn/câu/đến', () {
    for (final book in BibleReferenceTtsNormalizer.all66Books) {
      final spoken = BibleReferenceTtsNormalizer.normalize(
        '${book.canonical} 2:3-5',
      );
      expect(
        spoken,
        '${book.spokenName} đoạn hai câu ba đến năm',
        reason: 'Sách ${book.canonical} chưa chuẩn hóa đúng',
      );
    }
  });

  test('TtsController gửi văn bản đã chuẩn hóa nhưng vẫn tô sáng đúng địa chỉ gốc', () async {
    final engine = _CaptureTtsEngine();
    final controller = TtsController(engine: engine);
    const original = 'Xem Ma-thi-ơ 5:16-18 hôm nay.';
    controller.setChapterBlocks([
      const EpubBlock(
        id: 'b0',
        type: EpubBlockType.paragraph,
        runs: [InlineSpanRun(text: original)],
      ),
    ]);

    await controller.openAndTogglePlay();
    expect(
      engine.lastSpoken,
      'Xem Ma thi ơ đoạn năm câu mười sáu đến mười tám hôm nay.',
    );

    // Giả lập giọng đọc tới chữ "mười" trong câu chuẩn hóa -> ánh xạ về "Ma-thi-ơ 5:16-18"
    final idx = engine.lastSpoken.indexOf('mười');
    engine.onWordProgress?.call(idx, idx + 4);
    expect(controller.activeWordText, 'Ma-thi-ơ 5:16-18');
    controller.dispose();
  });

  testWidgets('Popup chú thích có lớp nền mờ BackdropFilter đủ đọc rõ nội dung', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showTransparentFootnote(
                context,
                content: 'Nội dung chú thích thuần túy',
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();

    expect(find.text('Nội dung chú thích thuần túy'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    final material = tester.widget<Material>(
      find.ancestor(
        of: find.text('Nội dung chú thích thuần túy'),
        matching: find.byType(Material),
      ).first,
    );
    expect(material.color, Colors.transparent);

    // Chạm để đóng
    await tester.tap(find.text('Nội dung chú thích thuần túy'));
    await tester.pumpAndSettle();
    expect(find.text('Nội dung chú thích thuần túy'), findsNothing);
  });

  test('Thư viện mặc định có sẵn cả 2 bản Kinh Thánh BĐHĐ 2010 và NVB 2002', () {
    expect(MockData.books.any((b) => b.id == DefaultBibles.bdhd2010Id), isTrue);
    expect(MockData.books.any((b) => b.id == DefaultBibles.nvb2002Id), isTrue);
    expect(DefaultBibles.bdhd2010.totalChapters, 66);
    expect(DefaultBibles.nvb2002.totalChapters, 66);
    final html = DefaultBibles.buildIndexHtml(DefaultBibles.nvb2002);
    expect(html.contains('New-Vietnamese-Bible-NVB'), isTrue);
    expect(html.contains('text-indent:-2em'), isTrue);
  });

  testWidgets('ReaderTocSheet hiển thị mục lục nhiều cấp', (tester) async {
    const doc = EpubDocument(
      title: 'Thiên Thư Test',
      author: 'A',
      chapters: [
        EpubChapter(index: 0, title: 'Chương 1', href: 'c1', blocks: []),
      ],
      tocEntries: [
        EpubTocEntry(title: 'Phần I', chapterIndex: 0, level: 0),
        EpubTocEntry(title: 'Chương 1', chapterIndex: 0, level: 1),
        EpubTocEntry(title: '1.1 Mở đầu', chapterIndex: 0, level: 2),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: ReaderTocSheet(
            document: doc,
            currentChapterIndex: 0,
            bookmarks: const [],
            highlights: const [],
            onJumpToChapter: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Phần I'), findsOneWidget);
    expect(find.text('Chương 1'), findsOneWidget);
    expect(find.text('1.1 Mở đầu'), findsOneWidget);
  });

  testWidgets('BookPageTurnView lật trang 3D khi chạm mép phải / trái', (tester) async {
    final controller = PageController();
    int lastPage = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: BookPageTurnView(
            controller: controller,
            itemCount: 3,
            onPageChanged: (i) => lastPage = i,
            itemBuilder: (_, i) => Center(child: Text('Trang ${i + 1}')),
          ),
        ),
      ),
    );

    expect(find.text('Trang 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('page_turn_next_zone')));
    await tester.pumpAndSettle();
    expect(lastPage, 1);
    expect(find.text('Trang 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('page_turn_prev_zone')));
    await tester.pumpAndSettle();
    expect(lastPage, 0);
    expect(find.text('Trang 1'), findsOneWidget);
    controller.dispose();
  });

  test('Chữ Christ đọc âm i (Crít), không đọc ai, và vẫn tô sáng đúng chữ gốc', () {
    final res = BibleReferenceTtsNormalizer.normalizeWithSpans(
      'Bình an của Đấng Christ và Chúa Jêsus-Christ trong Ma-thi-ơ 5:16-18.',
    );
    expect(
      res.spokenText,
      'Bình an của Đấng Crít và Chúa Giê-xu Crít trong Ma thi ơ đoạn năm câu mười sáu đến mười tám.',
    );

    final critIdx = res.spokenText.indexOf('Crít');
    final mapped = res.mapToDisplayRange(critIdx, critIdx + 4);
    expect(res.originalText.substring(mapped.$1, mapped.$2), 'Christ');
  });

  test('Số La Mã đọc như số tự nhiên tiếng Việt và không nhầm từ viết tắt', () {
    expect(BibleReferenceTtsNormalizer.romanToInt('I'), 1);
    expect(BibleReferenceTtsNormalizer.romanToInt('IV'), 4);
    expect(BibleReferenceTtsNormalizer.romanToInt('IX'), 9);
    expect(BibleReferenceTtsNormalizer.romanToInt('XIV'), 14);
    expect(BibleReferenceTtsNormalizer.romanToInt('XXI'), 21);
    expect(BibleReferenceTtsNormalizer.romanToInt('MMXXVI'), 2026);
    expect(BibleReferenceTtsNormalizer.romanToInt('IIII'), isNull);
    expect(BibleReferenceTtsNormalizer.romanToInt('VV'), isNull);

    expect(
      BibleReferenceTtsNormalizer.normalize('Phần I. Giới thiệu Chương IV và Mục IX'),
      'Phần một. Giới thiệu Chương bốn và Mục chín',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Thế kỷ XXI — từ II-IV đến V - VII'),
      'Thế kỷ hai mươi mốt — từ hai đến bốn đến năm đến bảy',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Sách I Cô-rinh-tô và II Ti-mô-thê'),
      'Sách Cô rinh tô nhất và Ti mô thê nhì',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('I Các Vua'),
      'Các Vua nhất',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('II Các Vua 6:16 và 1 Sa-mu-ên, 2 Sử-ký'),
      'Các Vua nhì đoạn sáu câu mười sáu và Sa mu ên nhất, Sử ký nhì',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('1 Giăng, II Giăng, III Giăng'),
      'Giăng nhất, Giăng nhì, Giăng ba',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Phụ lục L và Chương C, trang XL'),
      'Phụ lục năm mươi và Chương một trăm, trang bốn mươi',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('C. S. Lewis nộp CV tại Washington DC qua đĩa CD và tia X'),
      'C. S. Lewis nộp CV tại Washington DC qua đĩa CD và tia X',
    );
    expect(
      BibleReferenceTtsNormalizer.normalize('Lời cảm tạ (XII) của Vua Đa-vít II.'),
      'Lời cảm tạ (mười hai) của Vua Đa-vít hai.',
    );

    // Kiểm tra ánh xạ tô sáng karaoke về đúng số La Mã gốc và sách I Các Vua
    final res = BibleReferenceTtsNormalizer.normalizeWithSpans('Chương XXI rất ý nghĩa.');
    expect(res.spokenText, 'Chương hai mươi mốt rất ý nghĩa.');
    final idx = res.spokenText.indexOf('mươi');
    final mapped = res.mapToDisplayRange(idx, idx + 4);
    expect(res.originalText.substring(mapped.$1, mapped.$2), 'XXI');

    final bookRes = BibleReferenceTtsNormalizer.normalizeWithSpans('Đọc I Các Vua hôm nay.');
    expect(bookRes.spokenText, 'Đọc Các Vua nhất hôm nay.');
    final nhatIdx = bookRes.spokenText.indexOf('nhất');
    final bookMapped = bookRes.mapToDisplayRange(nhatIdx, nhatIdx + 4);
    expect(bookRes.originalText.substring(bookMapped.$1, bookMapped.$2), 'I Các Vua');
  });
}
