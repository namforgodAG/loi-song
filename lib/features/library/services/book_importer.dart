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
    Uint8List? overrideCoverBytes,
  }) {
    final format =
        BookFileFormat.fromFileName(fileName) ?? _detectFormatFromBytes(bytes);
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
        final doc = EpubParser.parseBytesCached(bytes, cacheKey: nowId);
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
          coverImageBytes: overrideCoverBytes ?? doc.coverImageBytes,
          sampleParagraphs: firstParagraphs.isNotEmpty
              ? firstParagraphs
              : ['Sách EPUB "${doc.title}" đã sẵn sàng để đọc.'],
          epubBytes: bytes,
          originalBytes: bytes,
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
          coverImageBytes: overrideCoverBytes,
          originalBytes: bytes,
          originalHtml: _wrapPlainTextAsHtml(
            title: _pick(overrideTitle, null, fallbackTitle),
            text: text,
          ),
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
          coverImageBytes: overrideCoverBytes,
          originalBytes: bytes,
          originalHtml: _markdownToHtml(
            title: _pick(overrideTitle, heading, fallbackTitle),
            raw: raw,
          ),
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Không tìm thấy nội dung văn bản trong tệp Markdown này.'],
          formatLabel: format.label,
          sourceLabel: source.label,
        );

      case BookFileFormat.docx:
        final docxResult = _parseDocxRich(bytes);
        final paras = docxResult.$1;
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
          coverImageBytes: overrideCoverBytes,
          originalBytes: bytes,
          originalHtml: docxResult.$2,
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
          coverImageBytes: overrideCoverBytes,
          originalBytes: bytes,
          originalHtml: raw,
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
          coverImageBytes: overrideCoverBytes,
          originalBytes: bytes,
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
    Uint8List? overrideCoverBytes,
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
      String fileName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'sach_tu_url.txt';
      try {
        fileName = Uri.decodeComponent(fileName);
      } catch (_) {}

      final disposition = response.headers.value('content-disposition');
      if (disposition != null) {
        final match = RegExp(
          r'filename\*?=(?:UTF-8' + "''" + r')?"?([^";]+)"?',
          caseSensitive: false,
        ).firstMatch(disposition);
        if (match != null) {
          final dispName = match.group(1)?.trim();
          if (dispName != null && dispName.isNotEmpty) {
            try {
              fileName = Uri.decodeComponent(dispName);
            } catch (_) {
              fileName = dispName;
            }
          }
        }
      }

      final normalizedName =
          (BookFileFormat.fromFileName(fileName) != null ||
              _detectFormatFromBytes(bytes) != null)
          ? fileName
          : '$fileName.txt';

      return importFromBytes(
        bytes: bytes,
        fileName: normalizedName,
        category: category,
        source: BookImportSource.url,
        overrideTitle: overrideTitle,
        overrideAuthor: overrideAuthor,
        overrideCoverBytes: overrideCoverBytes,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Đoán định dạng từ nội dung nhị phân khi tên file thiếu hoặc lạ (thường gặp trên Android).
  static BookFileFormat? _detectFormatFromBytes(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46) { // F
      return BookFileFormat.pdf;
    }

    // ZIP signature: PK\x03\x04 or PK\x05\x06 or PK\x07\x08
    if (bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        (bytes[2] == 0x03 || bytes[2] == 0x05 || bytes[2] == 0x07)) {
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        final names = archive.files
            .map((f) => f.name.replaceAll('\\', '/').toLowerCase())
            .toList();
        if (names.any((n) => n == 'meta-inf/container.xml' || n.endsWith('.opf'))) {
          return BookFileFormat.epub;
        }
        if (names.any((n) => n == 'word/document.xml')) {
          return BookFileFormat.docx;
        }
      } catch (_) {}
    }

    // Kiểm tra HTML đơn giản ở đầu file
    final sampleLen = bytes.length > 512 ? 512 : bytes.length;
    final head = utf8.decode(bytes.sublist(0, sampleLen), allowMalformed: true)
        .replaceFirst('\uFEFF', '')
        .trimLeft()
        .toLowerCase();
    if (head.startsWith('<!doctype html') || head.startsWith('<html')) {
      return BookFileFormat.html;
    }

    return null;
  }

  static String _escapeHtml(String s) {
    return s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }

  static String _wrapPlainTextAsHtml({
    required String title,
    required String text,
  }) {
    final paras = text
        .split(RegExp(r'\r?\n\s*\r?\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .map((p) => '<p>${_escapeHtml(p).replaceAll('\n', '<br/>')}</p>')
        .join('\n');
    return '''<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1.0"/>
<title>${_escapeHtml(title)}</title>
<style>
  body { font-family: Georgia, "Times New Roman", serif; line-height: 1.72; padding: 16px 22px; color: #1C1B18; background: #FAF9F6; }
  h1 { font-size: 1.45em; margin-bottom: 0.7em; }
  p { margin: 0 0 1em 0; white-space: pre-wrap; }
</style>
</head>
<body>
<h1>${_escapeHtml(title)}</h1>
$paras
</body>
</html>''';
  }

  static String _markdownToHtml({required String title, required String raw}) {
    final lines = raw.replaceFirst('\uFEFF', '').split(RegExp(r'\r?\n'));
    final body = StringBuffer();
    bool inCode = false;
    bool inList = false;

    String formatInline(String text) {
      var out = _escapeHtml(text);
      out = out.replaceAllMapped(
        RegExp(r'!\[([^\]]*)\]\(([^)]+)\)'),
        (m) => '<img src="${m.group(2)}" alt="${m.group(1)}" style="max-width:100%;border-radius:8px;"/>',
      );
      out = out.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
        (m) => '<a href="${m.group(2)}">${m.group(1)}</a>',
      );
      out = out.replaceAllMapped(
        RegExp(r'\*\*(.+?)\*\*'),
        (m) => '<strong>${m.group(1)}</strong>',
      );
      out = out.replaceAllMapped(
        RegExp(r'\*(.+?)\*'),
        (m) => '<em>${m.group(1)}</em>',
      );
      out = out.replaceAllMapped(
        RegExp(r'`([^`]+)`'),
        (m) => '<code>${m.group(1)}</code>',
      );
      return out;
    }

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('```')) {
        if (inList) {
          body.writeln('</ul>');
          inList = false;
        }
        body.writeln(inCode ? '</code></pre>' : '<pre><code>');
        inCode = !inCode;
        continue;
      }
      if (inCode) {
        body.writeln(_escapeHtml(line));
        continue;
      }
      if (trimmed.isEmpty) {
        if (inList) {
          body.writeln('</ul>');
          inList = false;
        }
        continue;
      }
      if (RegExp(r'^---+$').hasMatch(trimmed)) {
        body.writeln('<hr/>');
        continue;
      }
      final headingMatch = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
      if (headingMatch != null) {
        if (inList) {
          body.writeln('</ul>');
          inList = false;
        }
        final level = headingMatch.group(1)!.length;
        body.writeln('<h$level>${formatInline(headingMatch.group(2)!)}</h$level>');
        continue;
      }
      if (trimmed.startsWith('> ')) {
        if (inList) {
          body.writeln('</ul>');
          inList = false;
        }
        body.writeln('<blockquote>${formatInline(trimmed.substring(2))}</blockquote>');
        continue;
      }
      if (RegExp(r'^[-*]\s+').hasMatch(trimmed)) {
        if (!inList) {
          body.writeln('<ul>');
          inList = true;
        }
        body.writeln('<li>${formatInline(trimmed.replaceFirst(RegExp(r'^[-*]\s+'), ''))}</li>');
        continue;
      }
      if (inList) {
        body.writeln('</ul>');
        inList = false;
      }
      body.writeln('<p>${formatInline(trimmed)}</p>');
    }
    if (inList) body.writeln('</ul>');
    if (inCode) body.writeln('</code></pre>');

    return '''<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1.0"/>
<title>${_escapeHtml(title)}</title>
<style>
  body { font-family: Georgia, "Times New Roman", serif; line-height: 1.72; padding: 16px 22px; color: #1C1B18; background: #FAF9F6; }
  h1,h2,h3,h4 { line-height: 1.3; margin: 1.1em 0 0.45em; }
  blockquote { margin: 1em 0; padding: 10px 14px; border-left: 3px solid #B48A4A; background: #F3F1EC; font-style: italic; }
  pre { background: #EFECE6; padding: 12px; border-radius: 8px; overflow-x: auto; font-size: 0.9em; }
  code { background: #EFECE6; padding: 2px 5px; border-radius: 4px; font-size: 0.9em; }
  img { max-width: 100%; height: auto; border-radius: 8px; }
</style>
</head>
<body>
${body.toString()}
</body>
</html>''';
  }

  /// Đọc file DOCX giữ nguyên cấu trúc đoạn, heading, đậm/nghiêng/gạch chân,
  /// màu chữ, căn lề, bảng biểu và hình ảnh nhúng (`word/media/*`).
  static (List<String>, String) _parseDocxRich(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? findZip(String target) {
      final norm = target.replaceAll('\\', '/').toLowerCase();
      for (final f in archive.files) {
        if (f.name.replaceAll('\\', '/').toLowerCase() == norm) return f;
      }
      return null;
    }

    final docFile = findZip('word/document.xml');
    if (docFile == null) {
      throw const FormatException(
        'Tệp DOCX không hợp lệ (thiếu word/document.xml).',
      );
    }

    // Map rId -> data URI ảnh nhúng
    final mediaByRelId = <String, String>{};
    final relsFile = findZip('word/_rels/document.xml.rels');
    if (relsFile != null) {
      try {
        final relsDoc = XmlDocument.parse(
          _decodeUtf8Safe(Uint8List.fromList(relsFile.content)),
        );
        for (final rel in relsDoc.descendants.whereType<XmlElement>()) {
          if (rel.name.local.toLowerCase() != 'relationship') continue;
          final id = rel.getAttribute('Id');
          final target = rel.getAttribute('Target');
          if (id == null || target == null) continue;
          final clean = target.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
          final mediaPath = clean.startsWith('word/') ? clean : 'word/$clean';
          final mediaFile = findZip(mediaPath);
          if (mediaFile != null && mediaFile.content.isNotEmpty) {
            final lower = mediaPath.toLowerCase();
            final mime = lower.endsWith('.png')
                ? 'image/png'
                : lower.endsWith('.gif')
                ? 'image/gif'
                : lower.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
            mediaByRelId[id] =
                'data:$mime;base64,${base64Encode(mediaFile.content)}';
          }
        }
      } catch (_) {}
    }

    final xmlString = _decodeUtf8Safe(Uint8List.fromList(docFile.content));
    final xmlDoc = XmlDocument.parse(xmlString);
    final plainParagraphs = <String>[];
    final htmlBody = StringBuffer();

    String renderParagraph(XmlElement p) {
      final pPr = p.childElements
          .where((e) => e.name.local.toLowerCase() == 'ppr')
          .firstOrNull;
      String tag = 'p';
      String alignCss = '';
      if (pPr != null) {
        final styleEl = pPr.childElements
            .where((e) => e.name.local.toLowerCase() == 'pstyle')
            .firstOrNull;
        final styleVal = (styleEl?.attributes
                .where((a) => a.name.local.toLowerCase() == 'val')
                .firstOrNull
                ?.value ??
            '')
            .toLowerCase();
        if (styleVal.startsWith('heading1') || styleVal == 'title') {
          tag = 'h1';
        } else if (styleVal.startsWith('heading2')) {
          tag = 'h2';
        } else if (styleVal.startsWith('heading3')) {
          tag = 'h3';
        }
        final jc = pPr.childElements
            .where((e) => e.name.local.toLowerCase() == 'jc')
            .firstOrNull;
        final jcVal = jc?.attributes
            .where((a) => a.name.local.toLowerCase() == 'val')
            .firstOrNull
            ?.value;
        if (jcVal == 'center' || jcVal == 'right' || jcVal == 'justify') {
          alignCss = 'text-align:$jcVal;';
        }
      }

      final plainBuf = StringBuffer();
      final richBuf = StringBuffer();

      for (final child in p.children.whereType<XmlElement>()) {
        final local = child.name.local.toLowerCase();
        if (local == 'r') {
          final rPr = child.childElements
              .where((e) => e.name.local.toLowerCase() == 'rpr')
              .firstOrNull;
          final styles = <String>[];
          bool bold = false;
          bool italic = false;
          bool underline = false;
          if (rPr != null) {
            for (final pr in rPr.childElements) {
              final pn = pr.name.local.toLowerCase();
              if (pn == 'b') bold = true;
              if (pn == 'i') italic = true;
              if (pn == 'u') underline = true;
              if (pn == 'color') {
                final hex = pr.attributes
                    .where((a) => a.name.local.toLowerCase() == 'val')
                    .firstOrNull
                    ?.value;
                if (hex != null &&
                    RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
                  styles.add('color:#$hex');
                }
              }
            }
          }
          if (bold) styles.add('font-weight:700');
          if (italic) styles.add('font-style:italic');
          if (underline) styles.add('text-decoration:underline');

          final runBuf = StringBuffer();
          for (final rn in child.descendants.whereType<XmlElement>()) {
            final rl = rn.name.local.toLowerCase();
            if (rl == 't') {
              plainBuf.write(rn.innerText);
              runBuf.write(_escapeHtml(rn.innerText));
            } else if (rl == 'tab') {
              plainBuf.write(' ');
              runBuf.write('&emsp;');
            } else if (rl == 'br' || rl == 'cr') {
              plainBuf.write('\n');
              runBuf.write('<br/>');
            } else if (rl == 'blip') {
              final rEmbed = rn.attributes
                  .where((a) => a.name.local.toLowerCase() == 'embed')
                  .firstOrNull
                  ?.value;
              if (rEmbed != null && mediaByRelId.containsKey(rEmbed)) {
                runBuf.write(
                  '<img src="${mediaByRelId[rEmbed]}" style="max-width:100%;height:auto;margin:8px 0;"/>',
                );
              }
            }
          }
          if (runBuf.isNotEmpty) {
            richBuf.write(
              styles.isEmpty
                  ? runBuf.toString()
                  : '<span style="${styles.join(';')}">${runBuf.toString()}</span>',
            );
          }
        }
      }

      final plainText = plainBuf.toString().trim();
      if (plainText.isNotEmpty) {
        plainParagraphs.add(plainText);
      }
      if (richBuf.isEmpty) return '';
      final styleAttr = alignCss.isNotEmpty ? ' style="$alignCss"' : '';
      return '<$tag$styleAttr>${richBuf.toString()}</$tag>';
    }

    final bodyEl = xmlDoc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local.toLowerCase() == 'body')
        .firstOrNull;
    final container = bodyEl ?? xmlDoc.rootElement;
    for (final child in container.childElements) {
      final local = child.name.local.toLowerCase();
      if (local == 'p') {
        final html = renderParagraph(child);
        if (html.isNotEmpty) htmlBody.writeln(html);
      } else if (local == 'tbl') {
        htmlBody.writeln('<table style="border-collapse:collapse;width:100%;margin:12px 0;">');
        for (final tr in child.childElements
            .where((e) => e.name.local.toLowerCase() == 'tr')) {
          htmlBody.writeln('<tr>');
          for (final tc in tr.childElements
              .where((e) => e.name.local.toLowerCase() == 'tc')) {
            htmlBody.write('<td style="border:1px solid #d5cfc3;padding:6px 8px;vertical-align:top;">');
            for (final p in tc.childElements
                .where((e) => e.name.local.toLowerCase() == 'p')) {
              htmlBody.write(renderParagraph(p));
            }
            htmlBody.writeln('</td>');
          }
          htmlBody.writeln('</tr>');
        }
        htmlBody.writeln('</table>');
      }
    }

    final fullHtml = '''<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1.0"/>
<style>
  body { font-family: Georgia, "Times New Roman", serif; line-height: 1.65; padding: 16px 20px; color: #1C1B18; background: #FFFFFF; }
  h1,h2,h3 { line-height: 1.3; margin: 0.9em 0 0.4em; }
  p { margin: 0 0 0.7em; }
  img { max-width: 100%; height: auto; }
</style>
</head>
<body>
${htmlBody.toString()}
</body>
</html>''';

    return (plainParagraphs, fullHtml);
  }

  static List<String> _parseHtmlParagraphs(String rawHtml) {
    final withoutScripts = rawHtml
        .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ');
    final withBreaks = withoutScripts.replaceAll(
      RegExp(
        r'</(p|div|section|article|h1|h2|h3|h4|h5|h6|li|blockquote|tr|br)>|<br\s*/?>',
        caseSensitive: false,
      ),
      '\n',
    );
    final stripped = _decodeHtmlEntities(
      withBreaks.replaceAll(RegExp(r'<[^>]+>'), ' '),
    );
    return _splitParagraphs(stripped);
  }

  static String _decodeHtmlEntities(String input) {
    const named = {
      'nbsp': ' ',
      'amp': '&',
      'lt': '<',
      'gt': '>',
      'quot': '"',
      'apos': "'",
      'mdash': '—',
      'ndash': '–',
      'ldquo': '“',
      'rdquo': '”',
      'lsquo': '‘',
      'rsquo': '’',
      'hellip': '…',
      'copy': '©',
      'reg': '®',
      'trade': '™',
    };

    return input.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);'),
      (match) {
        final token = match.group(1)!;
        if (token.startsWith('#x') || token.startsWith('#X')) {
          final code = int.tryParse(token.substring(2), radix: 16);
          if (code != null) return String.fromCharCode(code);
        } else if (token.startsWith('#')) {
          final code = int.tryParse(token.substring(1));
          if (code != null) return String.fromCharCode(code);
        } else {
          final mapped = named[token.toLowerCase()];
          if (mapped != null) return mapped;
        }
        return match.group(0)!;
      },
    );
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
    var decoded = utf8.decode(bytes, allowMalformed: true);
    if (decoded.startsWith('\uFEFF')) {
      decoded = decoded.substring(1);
    }
    return decoded;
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
