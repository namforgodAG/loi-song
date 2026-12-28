import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@immutable
class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.description,
    required this.totalChapters,
    required this.currentChapter,
    required this.progress,
    required this.coverStartColor,
    required this.coverEndColor,
    required this.sampleParagraphs,
    this.hasAudio = false,
    this.epubAssetPath,
    this.epubBytes,
    this.formatLabel = 'EPUB',
    this.sourceLabel,
  });

  final String id;
  final String title;
  final String author;
  final String category;
  final String description;
  final int totalChapters;
  final int currentChapter;
  final double progress; // 0.0 -> 1.0
  final Color coverStartColor;
  final Color coverEndColor;
  final List<String> sampleParagraphs;
  final bool hasAudio;
  final String? epubAssetPath;

  /// Dữ liệu EPUB thô khi người dùng nhập file từ điện thoại hoặc liên kết URL.
  final Uint8List? epubBytes;

  /// Định dạng gốc của sách (EPUB, DOCX, TXT, MD, HTML, PDF).
  final String formatLabel;

  /// Nguồn nhập sách (Thiết bị, URL, Nhập tay, Thư viện mẫu...).
  final String? sourceLabel;
}
