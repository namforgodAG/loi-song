import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/services/epub_parser.dart';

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
}
