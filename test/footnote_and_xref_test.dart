import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/data/state/community_store.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/services/cross_library_search.dart';
import 'package:loi_song/features/reader/services/epub_parser.dart';
import 'package:loi_song/features/reader/widgets/cross_reference_sheet.dart';
import 'package:loi_song/features/reader/widgets/quote_share_sheet.dart';
import 'package:loi_song/features/reader/widgets/transparent_footnote_dialog.dart';

Uint8List _epubWithSpacedFootnote() {
  final archive = Archive();
  void addText(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addText('mimetype', 'application/epub+zip');
  addText(
    'META-INF/container.xml',
    '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>''',
  );
  addText(
    'OEBPS/content.opf',
    '''<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="uid">fn-space-test</dc:identifier>
    <dc:title>Kiểm thử chú thích</dc:title>
    <dc:creator>Thiên Thư</dc:creator>
    <dc:language>vi</dc:language>
  </metadata>
  <manifest>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="ch1"/></spine>
</package>''',
  );
  addText(
    'OEBPS/ch1.xhtml',
    '''<?xml version="1.0" encoding="utf-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<head><title>Chương 1</title></head>
<body>
  <p>Đấng Christ   <sup><a epub:type="noteref" href="#fn1">1</a></sup>   là ánh sáng thế gian.</p>
  <aside id="fn1" epub:type="footnote"><p>Chú giải về Đấng Christ.</p></aside>
</body>
</html>''',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  test(
    'Số chú thích nằm sát chữ trước đó và chỉ có đúng 1 khoảng trắng phía sau',
    () {
      final doc = EpubParser.parseBytes(_epubWithSpacedFootnote());
      final block = doc.chapters.first.blocks.first;
      expect(block.plainText, 'Đấng Christ[1] là ánh sáng thế gian.');

      final fnRun = block.runs.firstWhere((r) => r.footnoteId != null);
      expect(fnRun.text, '[1]');
      expect(fnRun.text.startsWith(' '), isFalse);
    },
  );

  testWidgets(
    'Popup chú thích có cỡ chữ nhỏ hơn văn bản chính một chút',
    (tester) async {
      const bodyFontSize = 20.0;
      final popupFontSize = (bodyFontSize * 0.85).clamp(11.0, 28.0);
      expect(popupFontSize, lessThan(bodyFontSize));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fromMode(ReadingThemeMode.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showTransparentFootnote(
                  context,
                  content: 'Chú thích ngắn gọn dễ đọc.',
                  fontSize: popupFontSize,
                ),
                child: const Text('Mở chú thích'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở chú thích'));
      await tester.pumpAndSettle();

      final textWidget = tester.widget<Text>(
        find.text('Chú thích ngắn gọn dễ đọc.'),
      );
      expect(textWidget.style?.fontSize, popupFontSize);
      expect(textWidget.style!.fontSize!, lessThan(bodyFontSize));
    },
  );

  testWidgets(
    'CrossLibraryResultsSheet hiển thị cả kết quả trong sách này, sách khác và Internet',
    (tester) async {
      const doc = EpubDocument(
        title: 'Sách Hiện Tại',
        author: 'A',
        chapters: [
          EpubChapter(
            index: 0,
            title: 'Chương 1: Mở đầu',
            href: 'c1',
            blocks: [
              EpubBlock(
                id: 'b1',
                type: EpubBlockType.paragraph,
                runs: [
                  InlineSpanRun(text: 'Ân điển Chúa luôn đầy đủ mỗi sáng.'),
                ],
              ),
            ],
          ),
        ],
      );
      const otherBook = Book(
        id: 'other_1',
        title: 'Sách Tham Khảo Khác',
        author: 'B',
        category: 'Thần học',
        description: 'Mô tả',
        totalChapters: 1,
        currentChapter: 1,
        progress: 0,
        coverStartColor: Color(0xFF1D3B4F),
        coverEndColor: Color(0xFF2D5C7A),
        sampleParagraphs: ['Bởi ân điển mà anh em được cứu.'],
      );

      final currentRes = CrossLibrarySearch.searchCurrentDocument(
        phrase: 'ân điển',
        document: doc,
        bookId: 'cur_1',
        bookTitle: doc.title,
      );
      final otherRes = CrossLibrarySearch.searchLibrary(
        phrase: 'ân điển',
        libraryBooks: const [otherBook],
        excludeBookId: 'cur_1',
      );
      final webLinks = CrossLibrarySearch.buildWebLinks('ân điển');

      expect(currentRes, isNotEmpty);
      expect(otherRes, isNotEmpty);
      expect(webLinks.length, greaterThanOrEqualTo(3));

      int? jumpedChapter;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fromMode(ReadingThemeMode.light),
          home: Scaffold(
            body: CrossLibraryResultsSheet(
              phrase: 'ân điển',
              currentBookResults: currentRes,
              libraryResults: otherRes,
              webLinks: webLinks,
              allBooks: const [otherBook],
              onJumpToCurrentChapter: (ch) => jumpedChapter = ch,
              onOpenBook: (_, _) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trong sách này (1)'), findsOneWidget);
      expect(find.text('Các sách khác trong thư viện (1)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Nguồn trên Internet'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Nguồn trên Internet'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đến chương đó'));
      await tester.pumpAndSettle();
      expect(jumpedChapter, 0);
    },
  );

  testWidgets(
    'Popup chú thích bỏ chữ Chú thích ở đầu, giữ đậm/nghiêng và căn đều nội dung',
    (tester) async {
      const raw =
          '<b>Chú thích 1:</b> Đấng <b>Christ</b> là <i>ánh sáng</i> thế gian.';
      expect(
        FootnoteContentFormatter.stripLeadingLabel(raw),
        'Đấng <b>Christ</b> là <i>ánh sáng</i> thế gian.',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fromMode(ReadingThemeMode.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showTransparentFootnote(
                  context,
                  content: raw,
                  fontSize: 15,
                ),
                child: const Text('Mở Rich Footnote'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở Rich Footnote'));
      await tester.pumpAndSettle();

      final rich = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText() == 'Đấng Christ là ánh sáng thế gian.',
        ),
      );
      expect(rich.textAlign, TextAlign.justify);
      expect(rich.text.toPlainText().contains('Chú thích'), isFalse);
      expect(rich.text.toPlainText().contains('<b>'), isFalse);

      final allSpans = <TextSpan>[];
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) allSpans.add(span);
        return true;
      });
      final boldSpan = allSpans.firstWhere((s) => s.text == 'Christ');
      final italicSpan = allSpans.firstWhere((s) => s.text == 'ánh sáng');
      expect(boldSpan.style?.fontWeight, FontWeight.w700);
      expect(italicSpan.style?.fontStyle, FontStyle.italic);
    },
  );

  test('buildObsidianQuoteMarkdown và buildSocialQuoteText tạo định dạng chuẩn', () {
    final md = buildObsidianQuoteMarkdown(
      quote: 'Bình an thật đến từ Chúa.',
      bookTitle: 'Suối Nguồn Bình An',
      author: 'Thiên Thư',
      chapterTitle: 'Chương 1',
      note: 'Rất khích lệ sáng nay.',
      now: DateTime(2026, 12, 29),
    );
    expect(md.contains('source: "Suối Nguồn Bình An"'), isTrue);
    expect(md.contains('date: 2026-12-29'), isTrue);
    expect(md.contains('> [!quote] Suối Nguồn Bình An — Chương 1'), isTrue);
    expect(md.contains('> Bình an thật đến từ Chúa.'), isTrue);
    expect(md.contains('### Suy ngẫm\nRất khích lệ sáng nay.'), isTrue);

    final social = buildSocialQuoteText(
      quote: 'Bình an thật đến từ Chúa.',
      bookTitle: 'Suối Nguồn Bình An',
      author: 'Thiên Thư',
      chapterTitle: 'Chương 1',
    );
    expect(social.contains('“Bình an thật đến từ Chúa.”'), isTrue);
    expect(social.contains('#ThienThu'), isTrue);
  });

  testWidgets('QuoteShareSheet gửi trích dẫn sang nhóm nhỏ thành công', (
    tester,
  ) async {
    final store = CommunityStore();
    final initialCount = store.selectedGroup.discussions.length;
    var sentCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: QuoteShareSheet(
            quote: 'Lời Chúa là ngọn đèn cho chân tôi.',
            bookTitle: 'Kinh Thánh',
            author: 'NVB 2002',
            chapterTitle: 'Thi Thiên 119',
            communityStore: store,
            onQuoteSentToGroup: () => sentCalled = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tạo trích dẫn'), findsOneWidget);
    expect(find.text('Lưu ảnh thẻ'), findsOneWidget);
    expect(find.text('Mở Obsidian'), findsOneWidget);
    expect(find.text('Chép Markdown'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Gửi trích dẫn sang nhóm nhỏ'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Gửi trích dẫn sang nhóm nhỏ'));
    await tester.pumpAndSettle();

    expect(sentCalled, isTrue);
    expect(store.selectedGroup.discussions.length, initialCount + 1);
    expect(
      store.selectedGroup.discussions.first.bookExcerpt,
      'Lời Chúa là ngọn đèn cho chân tôi.',
    );
    store.dispose();
  });
}
