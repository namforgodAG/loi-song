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
    this.coverImageBytes,
    this.originalHtml,
    this.originalBytes,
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

  /// Ảnh bìa sách trích xuất từ EPUB hoặc do người dùng chọn khi nhập sách.
  final Uint8List? coverImageBytes;

  /// HTML đầy đủ giữ nguyên thiết kế gốc (cho HTML, DOCX, Markdown).
  final String? originalHtml;

  /// Byte nguyên bản của tệp nhập vào (PDF, HTML, DOCX, EPUB, ...).
  final Uint8List? originalBytes;

  /// Định dạng gốc của sách (EPUB, DOCX, TXT, MD, HTML, PDF).
  final String formatLabel;

  /// Nguồn nhập sách (Thiết bị, URL, Nhập tay, Thư viện mẫu...).
  final String? sourceLabel;

  Book copyWith({
    int? currentChapter,
    double? progress,
    int? totalChapters,
    Uint8List? coverImageBytes,
  }) {
    return Book(
      id: id,
      title: title,
      author: author,
      category: category,
      description: description,
      totalChapters: totalChapters ?? this.totalChapters,
      currentChapter: currentChapter ?? this.currentChapter,
      progress: progress ?? this.progress,
      coverStartColor: coverStartColor,
      coverEndColor: coverEndColor,
      sampleParagraphs: sampleParagraphs,
      hasAudio: hasAudio,
      epubAssetPath: epubAssetPath,
      epubBytes: epubBytes,
      coverImageBytes: coverImageBytes ?? this.coverImageBytes,
      originalHtml: originalHtml,
      originalBytes: originalBytes,
      formatLabel: formatLabel,
      sourceLabel: sourceLabel,
    );
  }
}
