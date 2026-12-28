import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/features/library/services/book_importer.dart';

void main() {
  test('BookImporter nhập đúng file EPUB thật từ thiết bị', () {
    final bytes = File('assets/books/suoi_nguon_binh_an.epub').readAsBytesSync();
    final book = BookImporter.importFromBytes(
      bytes: bytes,
      fileName: 'suoi_nguon_binh_an.epub',
      category: 'Tĩnh nguyện',
      source: BookImportSource.device,
    );

    expect(book.title, 'Suối Nguồn Bình An');
    expect(book.formatLabel, 'EPUB');
    expect(book.epubBytes, isNotNull);
    expect(book.totalChapters, 3);
  });

  test('BookImporter nhập đúng file TXT, Markdown, HTML và PDF', () {
    final txtBook = BookImporter.importFromBytes(
      bytes: Uint8List.fromList(utf8.encode('Đoạn 1\n\nĐoạn 2')),
      fileName: 'tinh_nguyen_sang.txt',
      category: 'Tĩnh nguyện',
      source: BookImportSource.device,
    );
    expect(txtBook.formatLabel, 'TXT');
    expect(txtBook.sampleParagraphs.length, 2);

    final mdBook = BookImporter.importFromBytes(
      bytes: Uint8List.fromList(
        utf8.encode('# Bài học tuần này\n\nNội dung **quan trọng**.'),
      ),
      fileName: 'bai_hoc.md',
      category: 'Kinh Thánh',
      source: BookImportSource.url,
    );
    expect(mdBook.formatLabel, 'Markdown');
    expect(mdBook.title, 'Bài học tuần này');
    expect(mdBook.sampleParagraphs.join(' '), contains('quan trọng'));

    final htmlBook = BookImporter.importFromBytes(
      bytes: Uint8List.fromList(
        utf8.encode('<html><body><h1>Chào bạn</h1><p>Đoạn HTML.</p></body></html>'),
      ),
      fileName: 'trang_web.html',
      category: 'Đời sống',
      source: BookImportSource.url,
    );
    expect(htmlBook.formatLabel, 'HTML');
    expect(htmlBook.sampleParagraphs, contains('Đoạn HTML.'));

    final pdfBook = BookImporter.importFromBytes(
      bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
      fileName: 'tai_lieu_nhom.pdf',
      category: 'Thần học',
      source: BookImportSource.device,
    );
    expect(pdfBook.formatLabel, 'PDF');
    expect(pdfBook.title, 'tai lieu nhom');
  });

  test('BookImporter đọc đúng nội dung file DOCX tối giản', () {
    final archive = Archive();
    const docXml = '''<?xml version="1.0" encoding="UTF-8"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p><w:r><w:t>Xin chào hội thánh</w:t></w:r></w:p>
    <w:p><w:r><w:t>Đây là tài liệu Word mẫu.</w:t></w:r></w:p>
  </w:body>
</w:document>''';
    final xmlBytes = utf8.encode(docXml);
    archive.addFile(ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes));
    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));

    final docxBook = BookImporter.importFromBytes(
      bytes: zipBytes,
      fileName: 'bai_chia_se.docx',
      category: 'Đời sống',
      source: BookImportSource.device,
    );
    expect(docxBook.formatLabel, 'DOCX');
    expect(docxBook.sampleParagraphs, [
      'Xin chào hội thánh',
      'Đây là tài liệu Word mẫu.',
    ]);
  });

  test('BookImporter từ chối định dạng chưa hỗ trợ', () {
    expect(
      () => BookImporter.importFromBytes(
        bytes: Uint8List(0),
        fileName: 'archive.exe',
        category: 'Tĩnh nguyện',
        source: BookImportSource.device,
      ),
      throwsFormatException,
    );
  });

  test('BookImporter truyền coverImageBytes và nhận diện định dạng không đuôi', () {
    final samplePng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final epubBytes = File('assets/books/suoi_nguon_binh_an.epub').readAsBytesSync();

    // Không có đuôi .epub nhưng có magic bytes ZIP/EPUB + override bìa
    final bookNoExt = BookImporter.importFromBytes(
      bytes: epubBytes,
      fileName: 'sach_khong_duoi',
      category: 'Tĩnh nguyện',
      source: BookImportSource.device,
      overrideCoverBytes: samplePng,
    );
    expect(bookNoExt.formatLabel, 'EPUB');
    expect(bookNoExt.coverImageBytes, equals(samplePng));
    expect(bookNoExt.totalChapters, 3);

    // DOCX dùng default namespace không tiền tố w:
    final archive = Archive();
    const docXml = '''<?xml version="1.0" encoding="UTF-8"?>
<document xmlns="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <body><p><r><t>Nội dung Word không tiền tố</t></r></p></body>
</document>''';
    final xmlBytes = utf8.encode(docXml);
    archive.addFile(ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes));
    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final docxBook = BookImporter.importFromBytes(
      bytes: zipBytes,
      fileName: 'khong_duoi',
      category: 'Đời sống',
      source: BookImportSource.device,
    );
    expect(docxBook.formatLabel, 'DOCX');
    expect(docxBook.sampleParagraphs, ['Nội dung Word không tiền tố']);

    // HTML với entity đặc biệt & BOM
    final htmlBook = BookImporter.importFromBytes(
      bytes: Uint8List.fromList(
        utf8.encode('\uFEFF<html><body><p>&ldquo;Bình&nbsp;an&rdquo; &mdash; 123</p></body></html>'),
      ),
      fileName: 'trang_khong_duoi',
      category: 'Đời sống',
      source: BookImportSource.device,
    );
    expect(htmlBook.formatLabel, 'HTML');
    expect(htmlBook.sampleParagraphs, ['“Bình an” — 123']);
  });
}
