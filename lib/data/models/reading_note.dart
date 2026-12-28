import 'package:flutter/foundation.dart';

@immutable
class ReadingNote {
  const ReadingNote({
    required this.id,
    required this.bookTitle,
    required this.chapterLabel,
    required this.excerpt,
    this.note,
    required this.createdLabel,
  });

  final String id;
  final String bookTitle;
  final String chapterLabel;
  final String excerpt;
  final String? note;
  final String createdLabel;
}
