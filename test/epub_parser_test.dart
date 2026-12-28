import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/services/epub_parser.dart';

final _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Uint8List _buildEpub({
  required String opf,
  required Map<String, List<int>> files,
  String opfPath = 'OEBPS/content.opf',
}) {
  final archive = Archive();
  final containerXml = '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="$opfPath" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''';
  final containerBytes = utf8.encode(containerXml);
  archive.addFile(ArchiveFile('META-INF/container.xml', containerBytes.length, containerBytes));
  final opfBytes = utf8.encode(opf);
  archive.addFile(ArchiveFile(opfPath, opfBytes.length, opfBytes));
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  test('Phân tích chính xác 2 file EPUB mẫu tiếng Việt', () {
    final file1 = File('assets/books/suoi_nguon_binh_an.epub');
    final doc1 = EpubParser.parseBytes(file1.readAsBytesSync());

    expect(doc1.title, 'Suối Nguồn Bình An');
    expect(doc1.author, 'Mục sư Nguyễn Minh An');
    expect(doc1.chapters.length, 3);

    final ch1 = doc1.chapters.first;
    expect(ch1.title, contains('Chương 1'));
    expect(
      ch1.blocks.any((b) => b.type == EpubBlockType.image && (b.imageBytes?.isNotEmpty ?? false)),
      isTrue,
    );
    expect(
      ch1.blocks.any((b) => b.type == EpubBlockType.blockquote),
      isTrue,
    );
    expect(
      ch1.blocks.any((b) => b.runs.any((r) => r.isBold)),
      isTrue,
    );
    expect(
      ch1.blocks.any((b) => b.runs.any((r) => r.isItalic)),
      isTrue,
    );

    final file2 = File('assets/books/hanh_trinh_thi_thien.epub');
    final doc2 = EpubParser.parseBytes(file2.readAsBytesSync());
    expect(doc2.title, 'Hành Trình Đọc Sách Thi Thiên');
    expect(doc2.chapters.length, 3);
  });

  test('Đọc được EPUB có div/section lồng nhau, entity HTML, BOM, đường dẫn %20, ảnh SVG và bìa EPUB 3', () {
    const opf = '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Sách Thực Tế</dc:title>
    <dc:creator>Tác Giả Việt</dc:creator>
  </metadata>
  <manifest>
    <item id="cover" href="images/bia%20sach.png" media-type="image/png" properties="cover-image"/>
    <item id="ch1" href="text/chuong%201.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="ch1"/>
  </spine>
</package>''';

    // BOM + HTML5 named entities + unclosed <br> + nested div/section/article + SVG image
    final ch1Html = '\uFEFF<!DOCTYPE html><html><head><title>Chương Một</title></head><body>'
        '<div class="wrap"><section><article>'
        '<h1>Lời&nbsp;Mở&nbsp;Đầu</h1>'
        '<p>Chào &ldquo;bạn&rdquo; &mdash; đây là nội dung<br>nằm sâu trong div!</p>'
        '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">'
        '<image xlink:href="../images/bia%20sach.png"/></svg>'
        '<p><img src="../images/bia%20sach.png" alt="Minh hoạ"/></p>'
        '</article></section></div></body></html>';

    final epubBytes = _buildEpub(
      opf: opf,
      files: {
        'OEBPS/images/bia sach.png': _samplePng,
        'OEBPS/text/chuong 1.xhtml': utf8.encode(ch1Html),
      },
    );

    final doc = EpubParser.parseBytes(epubBytes);
    expect(doc.title, 'Sách Thực Tế');
    expect(doc.author, 'Tác Giả Việt');
    expect(doc.coverImageBytes, isNotNull);
    expect(doc.coverImageBytes!.length, _samplePng.length);
    expect(doc.chapters.length, 1);

    final blocks = doc.chapters.first.blocks;
    final fullText = blocks.map((b) => b.plainText).join('\n');
    expect(fullText, contains('Lời Mở Đầu'));
    expect(fullText, contains('“bạn” — đây là nội dung'));
    expect(fullText, contains('nằm sâu trong div!'));
    expect(blocks.where((b) => b.type == EpubBlockType.image).length, greaterThanOrEqualTo(1));
  });

  test('Trích xuất được ảnh bìa EPUB 2 qua meta name="cover"', () {
    const opf = '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>EPUB 2 Mẫu</dc:title>
    <meta name="cover" content="cover-img-id"/>
  </metadata>
  <manifest>
    <item id="cover-img-id" href="cover.png" media-type="image/png"/>
    <item id="ch1" href="ch1.html" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="ch1"/>
  </spine>
</package>''';

    final epubBytes = _buildEpub(
      opf: opf,
      files: {
        'OEBPS/cover.png': _samplePng,
        'OEBPS/ch1.html': utf8.encode('<html><body><div>Nội dung EPUB 2</div></body></html>'),
      },
    );

    final doc = EpubParser.parseBytes(epubBytes);
    expect(doc.coverImageBytes, isNotNull);
    expect(doc.coverImageBytes!.length, _samplePng.length);
    expect(doc.chapters.first.blocks.first.plainText, 'Nội dung EPUB 2');
  });

  test('Giữ nguyên CSS, bảng biểu và nhúng ảnh data URI trong rawHtml để xem thiết kế gốc', () {
    const opf = '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>EPUB Có CSS</dc:title>
  </metadata>
  <manifest>
    <item id="css" href="styles/book.css" media-type="text/css"/>
    <item id="img" href="images/pic.png" media-type="image/png"/>
    <item id="ch1" href="text/ch1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="ch1"/></spine>
</package>''';

    const css = '.gold-box { border: 2px solid #B48A4A; color: #7D4E24; }';
    const ch1 = '''<!DOCTYPE html><html><head><link rel="stylesheet" href="../styles/book.css"/></head>
<body><div class="gold-box"><table><tr><td>Ô dữ liệu</td></tr></table><img src="../images/pic.png"/></div></body></html>''';

    final epubBytes = _buildEpub(
      opf: opf,
      files: {
        'OEBPS/styles/book.css': utf8.encode(css),
        'OEBPS/images/pic.png': _samplePng,
        'OEBPS/text/ch1.xhtml': utf8.encode(ch1),
      },
    );

    final doc = EpubParser.parseBytes(epubBytes);
    final rawHtml = doc.chapters.first.rawHtml;
    expect(rawHtml, isNotNull);
    expect(rawHtml, contains('.gold-box { border: 2px solid #B48A4A;'));
    expect(rawHtml, contains('<table><tr><td>Ô dữ liệu</td></tr></table>'));
    expect(rawHtml, contains('data:image/png;base64,'));
  });
}
