import 'package:flutter/foundation.dart';

enum CrossReferenceType {
  /// Tham chiếu đến một cuốn sách khác trong thư viện nội bộ.
  book,

  /// Liên kết tham khảo an toàn trên Internet (mở bằng trình duyệt trong app).
  web,
}

@immutable
class CrossReference {
  const CrossReference({
    required this.id,
    required this.keyword,
    required this.type,
    required this.title,
    required this.sourceLabel,
    required this.excerpt,
    this.targetBookId,
    this.targetChapterIndex = 0,
    this.url,
  });

  final String id;

  /// Từ khóa / cụm từ đặc biệt xuất hiện trong văn bản sách.
  final String keyword;
  final CrossReferenceType type;
  final String title;
  final String sourceLabel;
  final String excerpt;

  /// Dùng khi type == book.
  final String? targetBookId;
  final int targetChapterIndex;

  /// Dùng khi type == web.
  final String? url;
}
