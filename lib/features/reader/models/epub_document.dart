import 'package:flutter/foundation.dart';

/// Một đoạn văn bản nhỏ có kèm định dạng in đậm / in nghiêng / chú thích bấm trực tiếp.
@immutable
class InlineSpanRun {
  const InlineSpanRun({
    required this.text,
    this.isBold = false,
    this.isItalic = false,
    this.footnoteId,
  });

  final String text;
  final bool isBold;
  final bool isItalic;

  /// Nếu khác null, đoạn chữ này là số/ký hiệu chú thích — chạm vào mở popup liền.
  final String? footnoteId;
}

enum EpubBlockType {
  heading,
  paragraph,
  blockquote,
  image,
  poetry,
  table,
  bibliography,
}

/// Một chú thích gắn trong đoạn văn.
@immutable
class InlineFootnote {
  const InlineFootnote({
    required this.id,
    required this.marker,
    required this.content,
  });

  final String id;
  final String marker;
  final String content;
}

/// Một mục trong mục lục nhiều cấp (Phần → Chương → Mục con).
@immutable
class EpubTocEntry {
  const EpubTocEntry({
    required this.title,
    required this.chapterIndex,
    this.level = 0,
    this.blockId,
  });

  final String title;
  final int chapterIndex;
  final int level;
  final String? blockId;
}

/// Một khối nội dung bên trong chương EPUB.
@immutable
class EpubBlock {
  const EpubBlock({
    required this.id,
    required this.type,
    this.runs = const [],
    this.imageBytes,
    this.imageAlt,
    this.tableRows = const [],
    this.footnotes = const [],
    this.sourceBlockId,
    this.sourceCharOffset = 0,
    this.isContinuation = false,
    this.prevBlockTypeOverride,
  });

  /// ID duy nhất dạng "ch0_b2" dùng để lưu vị trí đọc, highlight và ghi chú.
  final String id;
  final EpubBlockType type;
  final List<InlineSpanRun> runs;
  final Uint8List? imageBytes;
  final String? imageAlt;
  final List<List<String>> tableRows;
  final List<InlineFootnote> footnotes;

  /// ID gốc của đoạn văn trước khi tách trang (để khớp highlight & karaoke TTS xuyên trang).
  final String? sourceBlockId;

  /// Độ lệch ký tự của mảnh trang này bên trong đoạn văn gốc.
  final int sourceCharOffset;

  /// `true` nếu đây là phần tiếp nối của một đoạn văn dài sang trang sau (không thụt đầu dòng giả).
  final bool isContinuation;

  /// Loại khối liền trước trong chương gốc (giữ quy tắc không thụt đầu dòng sau tiêu đề xuyên qua biên trang).
  final EpubBlockType? prevBlockTypeOverride;

  String get canonicalId => sourceBlockId ?? id;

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
    this.rawHtml,
    this.footnotes = const {},
  });

  final int index;
  final String title;
  final String href;
  final List<EpubBlock> blocks;

  /// HTML nguyên bản đầy đủ (đã nhúng sẵn CSS, font, SVG và ảnh dạng data URI)
  /// để hiển thị chính xác toàn bộ thiết kế gốc trong chế độ "Gốc".
  final String? rawHtml;
  final Map<String, String> footnotes;
}

/// Toàn bộ nội dung của một cuốn sách EPUB.
@immutable
class EpubDocument {
  const EpubDocument({
    required this.title,
    required this.author,
    required this.chapters,
    this.coverImageBytes,
    this.tocEntries = const [],
    this.allFootnotes = const {},
  });

  final String title;
  final String author;
  final List<EpubChapter> chapters;
  final Uint8List? coverImageBytes;

  /// Mục lục nhiều cấp (nếu rỗng sẽ fallback về danh sách `chapters`).
  final List<EpubTocEntry> tocEntries;

  /// Toàn bộ chú thích trích xuất từ các tệp XHTML trong EPUB (`id` hoặc `path#id` -> nội dung).
  final Map<String, String> allFootnotes;
}
