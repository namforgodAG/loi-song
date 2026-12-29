import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loi_song/app.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/features/reader/models/reader_settings.dart';
import 'package:loi_song/features/reader/reader_screen.dart';
import 'package:loi_song/features/reader/services/epub_parser.dart';
import 'package:loi_song/features/reader/services/tts/neu_tts_engine.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _buildEpubWithFootnotesAndIntro() {
  final archive = Archive();

  void addString(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addString(
    'META-INF/container.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
  );

  addString(
    'OEBPS/content.opf',
    '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Kinh Thánh Học Thuật</dc:title>
    <dc:creator>Ban Biên Tập Thiên Thư</dc:creator>
  </metadata>
  <manifest>
    <item id="intro" href="intro.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="notes" href="notes.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="intro"/>
    <itemref idref="ch1"/>
  </spine>
</package>''',
  );

  addString(
    'OEBPS/intro.xhtml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<head><title>Phần Giới Thiệu Cựu Ước</title></head>
<body>
  <h1>Phần Giới Thiệu Cựu Ước</h1>
  <p>Bình an của Đấng Christ<a epub:type="noteref" href="notes.xhtml#fn1">1</a> soi sáng hội thánh.</p>
</body>
</html>''',
  );

  addString(
    'OEBPS/ch1.xhtml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
<head><title>Chương 1: Sáng Thế</title></head>
<body>
  <h1>Chương 1: Sáng Thế</h1>
  <p>Ban đầu Đức Chúa Trời dựng nên trời đất.</p>
</body>
</html>''',
  );

  addString(
    'OEBPS/notes.xhtml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<head><title>Chú thích</title></head>
<body>
  <aside id="fn1" epub:type="footnote">
    <p>Chú thích 1: Đấng Christ (Đấng Xức Dầu) là trung tâm của cả Cựu Ước và Tân Ước. <a role="doc-backlink" href="intro.xhtml#ref1">↩</a></p>
  </aside>
</body>
</html>''',
  );

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NeuTtsEngine.freeQuotaBlocked = false;
  });

  test('ReaderSettings mặc định căn lề pageMargin = 0.5 và tính padding chuẩn theo màn hình', () {
    const settings = ReaderSettings();
    expect(settings.pageMargin, 0.5);
    // Trên màn hình 400px: 400 * 0.12 * 0.5 = 24px mỗi bên
    expect(settings.horizontalPaddingFor(400), closeTo(24.0, 0.01));
    // Khi chỉnh lên 1.0: 400 * 0.12 * 1.0 = 48px mỗi bên
    expect(
      settings.copyWith(pageMargin: 1.0).horizontalPaddingFor(400),
      closeTo(48.0, 0.01),
    );
  });

  test('EpubParser trích xuất chú thích xuyên file XHTML và gắn footnoteId cho số chú thích', () {
    final epubBytes = _buildEpubWithFootnotesAndIntro();
    final doc = EpubParser.parseBytes(epubBytes);

    expect(doc.chapters.first.title, 'Phần Giới Thiệu Cựu Ước');
    expect(doc.allFootnotes['fn1'], contains('Đấng Christ (Đấng Xức Dầu)'));
    expect(doc.allFootnotes['fn1']!.contains('↩'), isFalse);

    final para = doc.chapters.first.blocks[1];
    expect(para.footnotes.length, 1);
    expect(para.footnotes.first.marker, '[1]');
    expect(para.runs.any((r) => r.footnoteId != null), isTrue);
  });

  test('NeuTtsEngine Cloud mode ánh xạ giọng Miền Nam v4 hợp lệ và dừng gọi ngay khi gặp 429', () async {
    expect(VieNeuSouthernVoices.cloudSlugForVoice('Thục Đoan'), 'nhat-thanh');
    expect(VieNeuSouthernVoices.cloudSlugForVoice('Ngọc Lan'), 'ngoc-lan');
    expect(VieNeuSouthernVoices.cloudSlugForVoice('Sơn Tường'), 'son-tuong');

    var networkCalls = 0;
    final mock429 = MockClient((req) async {
      networkCalls++;
      expect(req.url.toString(), NeuTtsEngine.cloudFreeEndpoint);
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['voice'], 'nhat-thanh');
      return http.Response('Too Many Requests', 429);
    });

    final engine = NeuTtsEngine(voiceId: 'Thục Đoan', httpClient: mock429);
    await expectLater(
      () => engine.synthesizeBytes('Thử giới hạn lượt miễn phí', speed: 1.0),
      throwsFormatException,
    );
    expect(NeuTtsEngine.freeQuotaBlocked, isTrue);
    expect(networkCalls, 1);

    // Lần gọi tiếp theo KHÔNG được chạm mạng nữa để bảo vệ IP người dùng
    await expectLater(
      () => engine.synthesizeBytes('Câu thứ hai không gọi mạng', speed: 1.0),
      throwsFormatException,
    );
    expect(networkCalls, 1);
    NeuTtsEngine.freeQuotaBlocked = false;
    await engine.dispose();
  });

  testWidgets('Thanh dưới cùng có nút Giọng đọc mở ngay bảng chọn giọng Miền Nam', (tester) async {
    await tester.pumpWidget(const LoiSongApp());
    await tester.pumpAndSettle();

    expect(find.text('Giọng đọc'), findsOneWidget);
    await tester.tap(find.text('Giọng đọc'));
    await tester.pumpAndSettle();

    expect(find.text('VieNeu Miền Nam'), findsOneWidget);
    expect(find.text('Thục Đoan · Nữ'), findsOneWidget);
  });

  testWidgets('ReaderScreen đồng bộ tiêu đề Phần Giới Thiệu ở cả trên và dưới, có nút Cuộn / Lật trang rõ ràng', (tester) async {
    final epubBytes = _buildEpubWithFootnotesAndIntro();
    final book = Book(
      id: 'intro_test_book',
      title: 'Kinh Thánh Học Thuật',
      author: 'Ban Biên Tập',
      category: 'Kinh Thánh',
      description: 'Bản kiểm thử đồng bộ tiêu đề và chú thích',
      totalChapters: 2,
      currentChapter: 1,
      progress: 0.5,
      coverStartColor: const Color(0xFF2D4A5E),
      coverEndColor: const Color(0xFF1B2E3C),
      sampleParagraphs: const [],
      epubBytes: epubBytes,
    );
    final store = TtsSettingsStore();
    await store.initialize();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.sepia),
        home: ReaderScreen(
          book: book,
          currentThemeMode: ReadingThemeMode.sepia,
          onThemeModeChanged: (_) {},
          ttsSettingsStore: store,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Thanh dưới hiển thị đồng bộ "Phần Giới Thiệu Cựu Ước · (1/2)", không bị ghi lệch "Chương 5"
    expect(find.textContaining('Phần Giới Thiệu Cựu Ước · (1/2)'), findsOneWidget);
    // Có thanh chọn giọng Miền Nam và cụm chuyển Cuộn / Lật trang ngay dưới cùng
    expect(find.text('Thục Đoan · Miền Nam'), findsOneWidget);
    expect(find.text('Cuộn'), findsOneWidget);
    expect(find.text('Lật trang'), findsOneWidget);

    // Chuyển sang Lật trang ngay từ thanh dưới cùng -> đồng bộ "Phần Giới Thiệu Cựu Ước · Trang 1/..."
    await tester.tap(find.text('Lật trang'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phần Giới Thiệu Cựu Ước · Trang 1/'), findsOneWidget);

    // Bấm nút chú thích mở pop-up kính mờ ngay lập tức
    await tester.tap(find.text('[1] Chú thích'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Đấng Christ (Đấng Xức Dầu)'), findsOneWidget);

    store.dispose();
  });
}
