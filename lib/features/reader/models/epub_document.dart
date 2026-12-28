import 'package:flutter/foundation.dart';

/// Một đoạn văn bản nhỏ có kèm định dạng in đậm / in nghiêng.
@immutable
class InlineSpanRun {
  const InlineSpanRun({
    required this.text,
    this.isBold = false,
    this.isItalic = false,
  });

  final String text;
  final bool isBold;
  final bool isItalic;
}

enum EpubBlockType { heading, paragraph, blockquote, image }

/// Một khối nội dung bên trong chương EPUB.
@immutable
class EpubBlock {
  const EpubBlock({
    required this.id,
    required this.type,
    this.runs = const [],
    this.imageBytes,
    this.imageAlt,
  });

  /// ID duy nhất dạng "ch0_b2" dùng để lưu vị trí đọc, highlight và ghi chú.
  final String id;
  final EpubBlockType type;
  final List<InlineSpanRun> runs;
  final Uint8List? imageBytes;
  final String? imageAlt;

  String get plainText => runs.map((r) => r.text).join().trim();
}

/// Một chương sách đã được phân tích từ file EPUB.
@immutable
class EpubChapter {
  const EpubChapter({
    required this.index,
    required this.title,
    required this.href,
    required this.blocks,
  });

  final int index;
  final String title;
  final String href;
  final List<EpubBlock> blocks;
}

/// Toàn bộ nội dung của một cuốn sách EPUB.
@immutable
class EpubDocument {
  const EpubDocument({
    required this.title,
    required this.author,
    required this.chapters,
  });

  final String title;
  final String author;
  final List<EpubChapter> chapters;
}
