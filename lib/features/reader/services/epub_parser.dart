import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../models/epub_document.dart';

/// Bộ phân tích file EPUB thuần Dart (không phụ thuộc WebView).
/// Giữ nguyên in đậm, in nghiêng, trích dẫn blockquote, tiêu đề, mục lục và hình ảnh.
class EpubParser {
  static Future<EpubDocument> loadFromAsset(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return parseBytes(bytes);
  }

  static EpubDocument parseBytes(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final fileMap = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (file.isFile) {
        fileMap[_normalizePath(file.name)] = file;
      }
    }

    // 1. Đọc META-INF/container.xml để tìm đường dẫn content.opf
    final containerFile = fileMap['META-INF/container.xml'];
    if (containerFile == null) {
      throw const FormatException('Không tìm thấy META-INF/container.xml');
    }
    final containerXml = XmlDocument.parse(utf8.decode(containerFile.content));
    final rootfilePath = containerXml
        .findAllElements('rootfile')
        .first
        .getAttribute('full-path');
    if (rootfilePath == null) {
      throw const FormatException('Không tìm thấy đường dẫn OPF trong container');
    }
    final opfPath = _normalizePath(rootfilePath);
    final opfDir = _dirname(opfPath);

    // 2. Đọc content.opf
    final opfFile = fileMap[opfPath];
    if (opfFile == null) {
      throw FormatException('Không tìm thấy file OPF: $opfPath');
    }
    final opfXml = XmlDocument.parse(utf8.decode(opfFile.content));
    final title = _firstElementText(opfXml, 'title') ?? 'Chưa rõ tên sách';
    final author = _firstElementText(opfXml, 'creator') ?? 'Không rõ tác giả';

    // 3. Manifest (id -> href) & Spine (thứ tự chương)
    final manifest = <String, String>{};
    for (final item in opfXml.findAllElements('item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id != null && href != null) {
        manifest[id] = _resolvePath(opfDir, href);
      }
    }

    final chapters = <EpubChapter>[];
    final itemRefs = opfXml.findAllElements('itemref').toList();
    for (var i = 0; i < itemRefs.length; i++) {
      final idRef = itemRefs[i].getAttribute('idref');
      final href = manifest[idRef];
      if (href == null) continue;
      final chapterFile = fileMap[href];
      if (chapterFile == null) continue;

      final chapterDir = _dirname(href);
      final rawHtml = utf8.decode(chapterFile.content);
      final parsed = _parseChapter(
        index: i,
        href: href,
        rawXml: rawHtml,
        chapterDir: chapterDir,
        fileMap: fileMap,
      );
      chapters.add(parsed);
    }

    return EpubDocument(title: title, author: author, chapters: chapters);
  }

  static EpubChapter _parseChapter({
    required int index,
    required String href,
    required String rawXml,
    required String chapterDir,
    required Map<String, ArchiveFile> fileMap,
  }) {
    final doc = XmlDocument.parse(rawXml);
    final body = doc.findAllElements('body').firstOrNull;
    final headTitle = _firstElementText(doc, 'title');

    String? headingTitle;
    final blocks = <EpubBlock>[];
    var blockIndex = 0;

    if (body != null) {
      for (final node in body.children) {
        if (node is! XmlElement) continue;
        final tag = node.name.local.toLowerCase();
        final id = 'ch${index}_b$blockIndex';

        if (tag == 'h1' || tag == 'h2' || tag == 'h3') {
          final runs = _extractInlineRuns(node);
          final text = runs.map((r) => r.text).join().trim();
          headingTitle ??= text;
          if (text.isNotEmpty) {
            blocks.add(
              EpubBlock(id: id, type: EpubBlockType.heading, runs: runs),
            );
            blockIndex++;
          }
        } else if (tag == 'p') {
          final runs = _extractInlineRuns(node);
          if (runs.any((r) => r.text.trim().isNotEmpty)) {
            blocks.add(
              EpubBlock(id: id, type: EpubBlockType.paragraph, runs: runs),
            );
            blockIndex++;
          }
        } else if (tag == 'blockquote') {
          final runs = _extractInlineRuns(node);
          if (runs.any((r) => r.text.trim().isNotEmpty)) {
            blocks.add(
              EpubBlock(id: id, type: EpubBlockType.blockquote, runs: runs),
            );
            blockIndex++;
          }
        } else if (tag == 'img') {
          final src = node.getAttribute('src');
          if (src != null) {
            final imgPath = _resolvePath(chapterDir, src);
            final imgFile = fileMap[imgPath];
            if (imgFile != null) {
              blocks.add(
                EpubBlock(
                  id: id,
                  type: EpubBlockType.image,
                  imageBytes: Uint8List.fromList(imgFile.content),
                  imageAlt: node.getAttribute('alt'),
                ),
              );
              blockIndex++;
            }
          }
        }
      }
    }

    return EpubChapter(
      index: index,
      title: headingTitle ?? headTitle ?? 'Chương ${index + 1}',
      href: href,
      blocks: blocks,
    );
  }

  static List<InlineSpanRun> _extractInlineRuns(
    XmlNode node, {
    bool isBold = false,
    bool isItalic = false,
  }) {
    final runs = <InlineSpanRun>[];
    for (final child in node.children) {
      if (child is XmlText) {
        final normalized = child.value.replaceAll(RegExp(r'\s+'), ' ');
        if (normalized.isNotEmpty) {
          runs.add(
            InlineSpanRun(
              text: normalized,
              isBold: isBold,
              isItalic: isItalic,
            ),
          );
        }
      } else if (child is XmlElement) {
        final tag = child.name.local.toLowerCase();
        final nextBold = isBold || tag == 'strong' || tag == 'b';
        final nextItalic = isItalic || tag == 'em' || tag == 'i';
        runs.addAll(
          _extractInlineRuns(child, isBold: nextBold, isItalic: nextItalic),
        );
      }
    }
    return runs;
  }

  static String? _firstElementText(XmlDocument doc, String localName) {
    final el = doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local.toLowerCase() == localName.toLowerCase())
        .firstOrNull;
    final text = el?.innerText.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static String _normalizePath(String raw) {
    return raw.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
  }

  static String _dirname(String path) {
    final idx = path.lastIndexOf('/');
    if (idx < 0) return '';
    return path.substring(0, idx);
  }

  static String _resolvePath(String baseDir, String relative) {
    final cleanRel = _normalizePath(relative);
    if (baseDir.isEmpty) return cleanRel;
    final parts = <String>[...baseDir.split('/'), ...cleanRel.split('/')];
    final resolved = <String>[];
    for (final part in parts) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (resolved.isNotEmpty) resolved.removeLast();
      } else {
        resolved.add(part);
      }
    }
    return resolved.join('/');
  }
}
