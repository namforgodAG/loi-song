import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/data/state/community_store.dart';
import 'package:loi_song/data/state/library_store.dart';
import 'package:loi_song/features/library/library_screen.dart';
import 'package:loi_song/features/library/services/book_importer.dart';
import 'package:loi_song/features/offline/offline_library_service.dart';
import 'package:loi_song/features/reader/reader_screen.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Uint8List _createNestedDivEpubWithCover() {
  final archive = Archive();
  const containerXml = '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''';
  const opf = '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Sách Nhập Có Bìa</dc:title>
    <dc:creator>Tác Giả Thử Nghiệm</dc:creator>
  </metadata>
  <manifest>
    <item id="cov" href="cover.png" media-type="image/png" properties="cover-image"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="ch1"/></spine>
</package>''';
  const ch1 = '''<html><body><div class="outer"><section>
    <h2>Chương Đầu Tiên</h2>
    <p>Nội dung sách thật hiển thị rõ ràng.</p>
  </section></div></body></html>''';

  final cBytes = utf8.encode(containerXml);
  final oBytes = utf8.encode(opf);
  final hBytes = utf8.encode(ch1);

  archive.addFile(ArchiveFile('META-INF/container.xml', cBytes.length, cBytes));
  archive.addFile(ArchiveFile('OEBPS/content.opf', oBytes.length, oBytes));
  archive.addFile(ArchiveFile('OEBPS/cover.png', _samplePng.length, _samplePng));
  archive.addFile(ArchiveFile('OEBPS/ch1.xhtml', hBytes.length, hBytes));

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LibraryScreen hiển thị ảnh bìa thật cho sách đã nhập', (tester) async {
    final epubBytes = _createNestedDivEpubWithCover();
    final importedBook = BookImporter.importFromBytes(
      bytes: epubBytes,
      fileName: 'sach_co_bia.epub',
      category: 'Tĩnh nguyện',
      source: BookImportSource.device,
    );
    expect(importedBook.coverImageBytes, isNotNull);

    final libraryStore = LibraryStore(initialBooks: [importedBook]);
    final communityStore = CommunityStore();
    final offlineService = OfflineLibraryService();
    final ttsSettingsStore = TtsSettingsStore();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: LibraryScreen(
            currentThemeMode: ReadingThemeMode.light,
            onThemeModeChanged: (_) {},
            communityStore: communityStore,
            libraryStore: libraryStore,
            offlineService: offlineService,
            ttsSettingsStore: ttsSettingsStore,
            onQuoteSentToGroup: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sách Nhập Có Bìa'), findsWidgets);
    // Xuất hiện ở cả thẻ Đang đọc tiếp (_MiniCover) và lưới sách (_BookGridItem)
    final memoryCovers = find.byWidgetPredicate(
      (w) => w is Image && w.image is MemoryImage,
    );
    expect(memoryCovers, findsNWidgets(2));
    // Logo Thiên Thư ở đầu trang Thư viện
    final logoImage = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == 'assets/images/thien_thu_logo.png',
    );
    expect(logoImage, findsOneWidget);
  });

  testWidgets('ReaderScreen hiển thị nội dung sách EPUB bọc trong div/section', (tester) async {
    final epubBytes = _createNestedDivEpubWithCover();
    final importedBook = Book(
      id: 'b_test',
      title: 'Sách Nhập Có Bìa',
      author: 'Tác Giả Thử Nghiệm',
      category: 'Tĩnh nguyện',
      description: 'Mô tả',
      totalChapters: 1,
      currentChapter: 1,
      progress: 0,
      coverStartColor: const Color(0xFF2D4A5E),
      coverEndColor: const Color(0xFF1B2E3C),
      sampleParagraphs: const [],
      epubBytes: epubBytes,
      coverImageBytes: _samplePng,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: ReaderScreen(
          book: importedBook,
          currentThemeMode: ReadingThemeMode.light,
          onThemeModeChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Chương Đầu Tiên'), findsWidgets);
    expect(
      find.textContaining(
        'Nội dung sách thật hiển thị rõ ràng.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });
}
