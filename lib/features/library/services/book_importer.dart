import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:xml/xml.dart';

import '../../../data/models/book.dart';
import '../../reader/services/epub_parser.dart';

/// Các nguồn nhập sách được hỗ trợ.
enum BookImportSource {
  device('Thiết bị / Drive / iCloud'),
  url('Liên kết URL'),
  manual('Nhập tay / Dán chữ');

  const BookImportSource(this.label);
  final String label;
}

/// Các định dạng file sách được hỗ trợ.
enum BookFileFormat {
  epub('EPUB', ['epub']),
  txt('TXT', ['txt']),
  md('Markdown', ['md', 'markdown']),
  docx('DOCX', ['docx']),
  html('HTML', ['html', 'htm', 'xhtml']),
  pdf('PDF', ['pdf']);

  const BookFileFormat(this.label, this.extensions);
  final String label;
  final List<String> extensions;

  static List<String> get allExtensions =>
      values.expand((f) => f.extensions).toList();

  static BookFileFormat? fromFileName(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return null;
    final ext = fileName.substring(dot + 1).toLowerCase().trim();
    for (final format in values) {
      if (format.extensions.contains(ext)) return format;
    }
    return null;
  }
}

/// Bộ phân tích & nhập file sách đa định dạng (EPUB, TXT, MD, DOCX, HTML, PDF)
/// từ thiết bị, Google Drive/iCloud hoặc liên kết Internet.
class BookImporter {
  static const List<String> supportedExtensions = [
    'epub',
    'txt',
    'md',
    'markdown',
    'docx',
    'html',
    'htm',
    'xhtml',
    'pdf',
  ];

  /// Nhập sách từ mảng byte của file (dùng chung cho file từ thiết bị & từ URL).
  static Book importFromBytes({
    required Uint8List bytes,
    required String fileName,
    required String category,
    required BookImportSource source,
    String? overrideTitle,
    String? overrideAuthor,
  }) {
    final format = BookFileFormat.fromFileName(fileName);
    if (format == null) {
      throw FormatException(
        'Định dạng file chưa được hỗ trợ: $fileName. '
        'Hãy chọn file .epub, .txt, .md, .docx, .html hoặc .pdf.',
      );
    }

    final fallbackTitle = _titleFromFileName(fileName);
    final colors = _coverColors(category, format);
    final nowId = 'b_imp_${DateTime.now().microsecondsSinceEpoch}';

    switch (format) {
      case BookFileFormat.epub:
        final doc = EpubParser.parseBytes(bytes);
        final firstParagraphs = doc.chapters
            .expand((ch) => ch.blocks)
            .map((b) => b.plainText)
            .where((t) => t.isNotEmpty)
            .take(4)
            .toList();
        return Book(
          id: nowId,
          title: _pick(overrideTitle, doc.title, fallbackTitle),
          author: _pick(overrideAuthor, doc.author, 'Chưa rõ tác giả'),
          category: category,
          description: firstParagraphs.isNotEmpty
              ? firstParagraphs.first
              : 'Sách EPUB được nhập từ ${source.label}.',
          totalChapters: doc.chapters.isEmpty ? 1 : doc.chapters.length,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: firstParagraphs.isNotEmpty
              ? firstParagraphs
              : ['Sách EPUB "${doc.title}" đã sẵn sàng để đọc.'],
          epubBytes: bytes,
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.txt:
        final text = _decodeUtf8Safe(bytes);
        final paras = _splitParagraphs(text);
        return Book(
          id: nowId,
          title: _pick(overrideTitle, null, fallbackTitle),
          author: _pick(overrideAuthor, null, 'Tệp văn bản TXT'),
          category: category,
          description: paras.isNotEmpty ? paras.first : 'Tệp TXT.',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Không tìm thấy nội dung văn bản trong tệp này.'],
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.md:
        final raw = _decodeUtf8Safe(bytes);
        final cleaned = _stripMarkdown(raw);
        final paras = _splitParagraphs(cleaned);
        final heading = _extractMarkdownTitle(raw);
        return Book(
          id: nowId,
          title: _pick(overrideTitle, heading, fallbackTitle),
          author: _pick(overrideAuthor, null, 'Tệp Markdown'),
          category: category,
          description: paras.isNotEmpty ? paras.first : 'Tệp Markdown.',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Không tìm thấy nội dung văn bản trong tệp Markdown này.'],
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.docx:
        final paras = _parseDocxParagraphs(bytes);
        return Book(
          id: nowId,
          title: _pick(overrideTitle, null, fallbackTitle),
          author: _pick(overrideAuthor, null, 'Tài liệu Word'),
          category: category,
          description: paras.isNotEmpty ? paras.first : 'Tài liệu DOCX.',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Không đọc được đoạn văn bản nào trong tài liệu DOCX.'],
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.html:
        final raw = _decodeUtf8Safe(bytes);
        final paras = _parseHtmlParagraphs(raw);
        return Book(
          id: nowId,
          title: _pick(overrideTitle, null, fallbackTitle),
          author: _pick(overrideAuthor, null, 'Trang HTML / Web'),
          category: category,
          description: paras.isNotEmpty ? paras.first : 'Tài liệu HTML.',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Không tìm thấy nội dung văn bản trong tệp HTML này.'],
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.pdf:
        final sizeKb = (bytes.length / 1024).ceil();
        return Book(
          id: nowId,
          title: _pick(overrideTitle, null, fallbackTitle),
          author: _pick(overrideAuthor, null, 'Tài liệu PDF'),
          category: category,
          description: 'Tệp PDF ($sizeKb KB) được nhập từ ${source.label}.',
          totalChapters: 1,
          currentChapter: 1,
          progress: 0.0,
          coverStartColor: colors.$1,
          coverEndColor: colors.$2,
          sampleParagraphs: [
            'Đã nhập thành công tệp PDF “$fallbackTitle” ($sizeKb KB) từ ${source.label}.',
            'Lưu ý: Để đọc PDF hiển thị trang nguyên bản trên Android/iOS, bạn có thể gắn thêm gói `pdfrx` hoặc `syncfusion_flutter_pdfviewer` ở bước phát hành.',
          ],
          formatLabel: format.label,
          sourceLabel: source.label,
        );
    }
  }

  /// Tải file sách trực tiếp từ liên kết HTTP/HTTPS an toàn.
  static Future<Book> importFromUrl({
    required String url,
    required String category,
    String? overrideTitle,
    String? overrideAuthor,
  }) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      throw const FormatException(
        'Liên kết không hợp lệ. Vui lòng nhập URL bắt đầu bằng https:// hoặc http://.',
      );
    }

    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Không tải được tệp (mã lỗi ${response.statusCode}).',
          uri: uri,
        );
      }

      final bytes = await consolidateHttpClientResponseBytes(response);
      final fileName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'sach_tu_url.txt';
      final normalizedName = BookFileFormat.fromFileName(fileName) != null
          ? fileName
          : '$fileName.txt';

      return importFromBytes(
        bytes: bytes,
        fileName: normalizedName,
        category: category,
        source: BookImportSource.url,
        overrideTitle: overrideTitle,
        overrideAuthor: overrideAuthor,
      );
    } finally {
      client.close(force: true);
    }
  }

  static List<String> _parseDocxParagraphs(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docFile = archive.files.firstWhere(
      (f) => f.name.replaceAll('\\', '/').toLowerCase() == 'word/document.xml',
      orElse: () => throw const FormatException(
        'Tệp DOCX không hợp lệ (thiếu word/document.xml).',
      ),
    );
    final xmlDoc = XmlDocument.parse(utf8.decode(docFile.content, allowMalformed: true));
    final paragraphs = <String>[];
    for (final p in xmlDoc.findAllElements('w:p')) {
      final text = p
          .findAllElements('w:t')
          .map((t) => t.innerText)
          .join()
          .trim();
      if (text.isNotEmpty) {
        paragraphs.add(text);
      }
    }
    return paragraphs;
  }

  static List<String> _parseHtmlParagraphs(String rawHtml) {
    final withoutScripts = rawHtml
        .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ');
    final withBreaks = withoutScripts.replaceAll(
      RegExp(r'</(p|div|h1|h2|h3|h4|li|blockquote|br)>|<br\s*/?>', caseSensitive: false),
      '\n',
    );
    final stripped = withBreaks
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"');
    return _splitParagraphs(stripped);
  }

  static String? _extractMarkdownTitle(String raw) {
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('# ')) {
        return trimmed.substring(2).trim();
      }
    }
    return null;
  }

  static String _stripMarkdown(String raw) {
    return raw
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAllMapped(
          RegExp(r'\*\*(.*?)\*\*'),
          (m) => m.group(1) ?? '',
        )
        .replaceAllMapped(
          RegExp(r'\*(.*?)\*'),
          (m) => m.group(1) ?? '',
        )
        .replaceAllMapped(
          RegExp(r'`([^`]+)`'),
          (m) => m.group(1) ?? '',
        );
  }

  static List<String> _splitParagraphs(String text) {
    return text
        .split(RegExp(r'\r?\n+'))
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  static String _decodeUtf8Safe(Uint8List bytes) {
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String _titleFromFileName(String fileName) {
    final base = fileName.split('/').last.split('\\').last;
    final dot = base.lastIndexOf('.');
    final withoutExt = dot > 0 ? base.substring(0, dot) : base;
    final spaced = withoutExt.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return spaced.isEmpty ? 'Sách mới nhập' : spaced;
  }

  static String _pick(String? preferred, String? detected, String fallback) {
    if (preferred != null && preferred.trim().isNotEmpty) {
      return preferred.trim();
    }
    if (detected != null && detected.trim().isNotEmpty) {
      return detected.trim();
    }
    return fallback;
  }

  static (Color, Color) _coverColors(String category, BookFileFormat format) {
    if (format == BookFileFormat.pdf) {
      return (const Color(0xFF7A3E3E), const Color(0xFF472121));
    }
    return switch (category) {
      'Kinh Thánh' => (const Color(0xFF7D4E24), const Color(0xFF4A2E14)),
      'Đời sống' => (const Color(0xFF3F5E4D), const Color(0xFF24382D)),
      'Thần học' => (const Color(0xFF5C4B66), const Color(0xFF33293A)),
      _ => (const Color(0xFF2D4A5E), const Color(0xFF1B2E3C)),
    };
  }
}
