import 'dart:collection';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../models/epub_document.dart';

/// Bộ phân tích file EPUB thuần Dart (không phụ thuộc WebView).
/// - Đọc đệ quy mọi thẻ bao (`div`, `section`, `article`, `main`, `figure`, `ul`/`ol`, ...).
/// - Hỗ trợ thực thể HTML (`&nbsp;`, `&mdash;`, `&ldquo;`, ...), đường dẫn mã hoá URL (`%20`), BOM.
/// - Tự động trích xuất ảnh bìa (EPUB 3 `cover-image`, EPUB 2 `<meta name="cover">`, `<guide>`, fallback).
/// - Giữ nguyên in đậm, in nghiêng, trích dẫn `blockquote`, tiêu đề, mục lục và hình ảnh (`<img>`, SVG `<image>`).
class EpubParser {
  static const int _maxCachedDocs = 4;
  static final LinkedHashMap<String, EpubDocument> _docCache =
      LinkedHashMap<String, EpubDocument>();

  static String _fingerprintBytes(Uint8List bytes, {String? cacheKey}) {
    final len = bytes.length;
    var hash = len;
    if (len > 0) {
      final step = (len / 24).ceil().clamp(1, len);
      for (var i = 0; i < len; i += step) {
        hash = ((hash * 31) + bytes[i]) & 0x7fffffff;
      }
      hash = ((hash * 31) + bytes[len - 1]) & 0x7fffffff;
    }
    return '${cacheKey ?? 'bytes'}|$len|$hash';
  }

  static void _putCache(String key, EpubDocument doc) {
    _docCache.remove(key);
    if (_docCache.length >= _maxCachedDocs) {
      _docCache.remove(_docCache.keys.first);
    }
    _docCache[key] = doc;
  }

  /// Xoá cache khi người dùng gỡ sách khỏi thư viện.
  static void evictCache([String? bookId]) {
    if (bookId == null) {
      _docCache.clear();
      return;
    }
    _docCache.removeWhere((k, _) => k.startsWith('$bookId|'));
  }

  /// Phân tích EPUB có lưu bộ nhớ đệm LRU (mở lại cùng cuốn sách tức thì 0ms).
  static EpubDocument parseBytesCached(Uint8List bytes, {String? cacheKey}) {
    final key = _fingerprintBytes(bytes, cacheKey: cacheKey);
    final hit = _docCache.remove(key);
    if (hit != null) {
      _docCache[key] = hit;
      return hit;
    }
    final parsed = parseBytes(bytes);
    _putCache(key, parsed);
    return parsed;
  }

  /// Phân tích EPUB bất đồng bộ trên isolate phụ cho tệp lớn (>48KB) để giao diện luôn mượt 60fps.
  static Future<EpubDocument> parseBytesAsync(
    Uint8List bytes, {
    String? cacheKey,
  }) async {
    final key = _fingerprintBytes(bytes, cacheKey: cacheKey);
    final hit = _docCache.remove(key);
    if (hit != null) {
      _docCache[key] = hit;
      return hit;
    }
    final parsed = bytes.length > 48 * 1024
        ? await compute(parseBytes, bytes)
        : parseBytes(bytes);
    _putCache(key, parsed);
    return parsed;
  }

  static const Map<String, String> _htmlEntities = {
    'nbsp': ' ',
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
    'bull': '•',
    'middot': '·',
    'laquo': '«',
    'raquo': '»',
    'times': '×',
    'divide': '÷',
    'deg': '°',
    'plusmn': '±',
    'frac12': '½',
    'frac14': '¼',
    'frac34': '¾',
    'ensp': ' ',
    'emsp': ' ',
    'thinsp': ' ',
    'zwnj': '',
    'zwj': '',
    'shy': '',
    'apos': "'",
  };

  static const Set<String> _imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
  };

  static const Set<String> _headingTags = {
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
  };

  static const Set<String> _paragraphTags = {
    'p',
    'li',
    'dt',
    'dd',
    'pre',
    'figcaption',
  };

  static const Set<String> _containerTags = {
    'body',
    'div',
    'section',
    'article',
    'main',
    'header',
    'footer',
    'aside',
    'nav',
    'figure',
    'ul',
    'ol',
    'dl',
    'table',
    'thead',
    'tbody',
    'tfoot',
    'tr',
    'td',
    'th',
    'center',
    'form',
    'fieldset',
    'address',
    'svg',
    'g',
  };

  static Future<EpubDocument> loadFromAsset(String assetPath) async {
    final cached = _docCache.remove('asset|$assetPath');
    if (cached != null) {
      _docCache['asset|$assetPath'] = cached;
      return cached;
    }
    final byteData = await rootBundle.load(assetPath);
    final bytes = Uint8List.fromList(
      byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      ),
    );
    final parsed = bytes.length > 48 * 1024
        ? await compute(parseBytes, bytes)
        : parseBytes(bytes);
    _putCache('asset|$assetPath', parsed);
    return parsed;
  }

  static EpubDocument parseBytes(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final fileMap = <String, ArchiveFile>{};
    final lowerFileMap = <String, ArchiveFile>{};

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final normalized = _normalizePath(file.name);
      fileMap[normalized] = file;
      lowerFileMap[normalized.toLowerCase()] = file;
    }

    ArchiveFile? lookupFile(String path) {
      final clean = _normalizePath(path);
      return fileMap[clean] ?? lowerFileMap[clean.toLowerCase()];
    }

    // 1. Đọc META-INF/container.xml để tìm đường dẫn content.opf
    String? opfPath;
    final containerFile = lookupFile('META-INF/container.xml');
    if (containerFile != null) {
      try {
        final containerXml = _parseXmlSafe(_decodeBytes(containerFile.content));
        final rootfilePath = containerXml
            .findAllElements('rootfile')
            .firstOrNull
            ?.getAttribute('full-path');
        if (rootfilePath != null && rootfilePath.trim().isNotEmpty) {
          opfPath = _normalizePath(rootfilePath);
        }
      } catch (_) {
        // Sẽ thử tìm file .opf trực tiếp bên dưới.
      }
    }

    if (opfPath == null || lookupFile(opfPath) == null) {
      opfPath = fileMap.keys
          .where((k) => k.toLowerCase().endsWith('.opf'))
          .firstOrNull;
    }

    if (opfPath == null) {
      throw const FormatException(
        'Tệp EPUB không hợp lệ (không tìm thấy tệp cấu trúc .opf).',
      );
    }

    final opfFile = lookupFile(opfPath);
    if (opfFile == null) {
      throw FormatException('Không tìm thấy file OPF: $opfPath');
    }

    final opfDir = _dirname(opfPath);
    final opfXml = _parseXmlSafe(_decodeBytes(opfFile.content));
    final title = _firstElementText(opfXml, 'title') ?? 'Chưa rõ tên sách';
    final author = _firstElementText(opfXml, 'creator') ?? 'Không rõ tác giả';

    // 2. Manifest (id -> item info)
    final manifest = <String, _ManifestItem>{};
    for (final item in _elementsByLocalName(opfXml, 'item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id == null || href == null) continue;
      manifest[id] = _ManifestItem(
        id: id,
        href: _resolvePath(opfDir, href),
        mediaType: (item.getAttribute('media-type') ?? '').toLowerCase(),
        properties: (item.getAttribute('properties') ?? '').toLowerCase(),
      );
    }

    // 3. Trích xuất ảnh bìa (EPUB 3 / EPUB 2 / guide / fallback)
    final coverBytes = _extractCoverBytes(
      opfXml: opfXml,
      opfDir: opfDir,
      manifest: manifest,
      fileMap: fileMap,
      lookupFile: lookupFile,
    );

    // 3b. Quét trước toàn bộ chú thích (footnotes / endnotes) trên khắp các tệp XHTML
    // để dù chú thích nằm cuối chương hay nằm ở tệp riêng (notes.xhtml), bấm vào số chú thích
    // vẫn pop-up tức thì mà không bị nhảy trang.
    final allFootnotes = _extractArchiveFootnotes(fileMap);

    // 4. Đọc chương theo thứ tự spine
    final chapters = <EpubChapter>[];
    final itemRefs = _elementsByLocalName(opfXml, 'itemref').toList();
    for (var i = 0; i < itemRefs.length; i++) {
      final idRef = itemRefs[i].getAttribute('idref');
      final item = manifest[idRef];
      if (item == null) continue;
      final chapterFile = lookupFile(item.href);
      if (chapterFile == null) continue;

      final chapterDir = _dirname(item.href);
      final rawHtml = _decodeBytes(chapterFile.content);
      final parsed = _parseChapter(
        index: chapters.length,
        href: item.href,
        rawXml: rawHtml,
        chapterDir: chapterDir,
        lookupFile: lookupFile,
        allFootnotes: allFootnotes,
      );
      if (parsed.blocks.isNotEmpty) {
        chapters.add(parsed);
      }
    }

    // 5. Fallback: nếu spine không đọc được chương nào, quét trực tiếp file XHTML/HTML
    if (chapters.isEmpty) {
      final htmlPaths =
          fileMap.keys
              .where((k) {
                final lower = k.toLowerCase();
                final base = lower.split('/').last;
                return (lower.endsWith('.xhtml') ||
                        lower.endsWith('.html') ||
                        lower.endsWith('.htm')) &&
                    !base.contains('toc') &&
                    !base.contains('nav');
              })
              .toList()
            ..sort();
      for (final path in htmlPaths) {
        final f = fileMap[path];
        if (f == null) continue;
        final parsed = _parseChapter(
          index: chapters.length,
          href: path,
          rawXml: _decodeBytes(f.content),
          chapterDir: _dirname(path),
          lookupFile: lookupFile,
          allFootnotes: allFootnotes,
        );
        if (parsed.blocks.isNotEmpty) {
          chapters.add(parsed);
        }
      }
    }

    return EpubDocument(
      title: title,
      author: author,
      chapters: chapters,
      coverImageBytes: coverBytes,
      allFootnotes: allFootnotes,
    );
  }

  static Uint8List? _extractCoverBytes({
    required XmlDocument opfXml,
    required String opfDir,
    required Map<String, _ManifestItem> manifest,
    required Map<String, ArchiveFile> fileMap,
    required ArchiveFile? Function(String path) lookupFile,
  }) {
    Uint8List? bytesFromPath(String? path) {
      if (path == null || path.isEmpty) return null;
      final file = lookupFile(path);
      if (file == null || file.content.isEmpty) return null;
      return Uint8List.fromList(file.content);
    }

    // 1. EPUB 3: properties="cover-image"
    for (final item in manifest.values) {
      if (item.properties.split(RegExp(r'\s+')).contains('cover-image')) {
        final b = bytesFromPath(item.href);
        if (b != null) return b;
      }
    }

    // 2. EPUB 2: <meta name="cover" content="id-or-href"/>
    for (final meta in _elementsByLocalName(opfXml, 'meta')) {
      final name = (meta.getAttribute('name') ?? '').toLowerCase();
      if (name != 'cover') continue;
      final content = meta.getAttribute('content')?.trim();
      if (content == null || content.isEmpty) continue;

      final manifestItem = manifest[content];
      if (manifestItem != null) {
        if (manifestItem.isImage) {
          final b = bytesFromPath(manifestItem.href);
          if (b != null) return b;
        } else {
          final extracted = _extractFirstImageFromXhtml(
            manifestItem.href,
            lookupFile,
          );
          if (extracted != null) return extracted;
        }
      } else {
        final direct = bytesFromPath(_resolvePath(opfDir, content));
        if (direct != null) return direct;
      }
    }

    // 3. Guide: <reference type="cover" href="..."/>
    for (final ref in _elementsByLocalName(opfXml, 'reference')) {
      final type = (ref.getAttribute('type') ?? '').toLowerCase();
      final href = ref.getAttribute('href');
      if (type != 'cover' || href == null || href.trim().isEmpty) continue;
      final resolved = _resolvePath(opfDir, href);
      if (_isImagePath(resolved)) {
        final b = bytesFromPath(resolved);
        if (b != null) return b;
      } else {
        final extracted = _extractFirstImageFromXhtml(resolved, lookupFile);
        if (extracted != null) return extracted;
      }
    }

    // 4. Manifest image item whose id or href contains "cover"
    for (final item in manifest.values) {
      if (!item.isImage) continue;
      final idLower = item.id.toLowerCase();
      final hrefLower = item.href.toLowerCase();
      if (idLower.contains('cover') || hrefLower.contains('cover')) {
        final b = bytesFromPath(item.href);
        if (b != null) return b;
      }
    }

    // 5. Fallback: any image file in zip named *cover*
    for (final path in fileMap.keys) {
      if (_isImagePath(path) && path.toLowerCase().contains('cover')) {
        final b = bytesFromPath(path);
        if (b != null) return b;
      }
    }

    return null;
  }

  static Uint8List? _extractFirstImageFromXhtml(
    String xhtmlPath,
    ArchiveFile? Function(String path) lookupFile,
  ) {
    final file = lookupFile(xhtmlPath);
    if (file == null) return null;
    final dir = _dirname(xhtmlPath);
    final raw = _decodeBytes(file.content);

    try {
      final doc = _parseXmlSafe(raw);
      for (final el in doc.descendants.whereType<XmlElement>()) {
        final src = _imageSourceFromElement(el);
        if (src != null) {
          final imgFile = lookupFile(_resolvePath(dir, src));
          if (imgFile != null && imgFile.content.isNotEmpty) {
            return Uint8List.fromList(imgFile.content);
          }
        }
      }
    } catch (_) {
      final match = RegExp(
        r'''(?:src|href)\s*=\s*["']([^"']+\.(?:jpe?g|png|webp|gif))["']''',
        caseSensitive: false,
      ).firstMatch(raw);
      if (match != null) {
        final imgFile = lookupFile(_resolvePath(dir, match.group(1)!));
        if (imgFile != null && imgFile.content.isNotEmpty) {
          return Uint8List.fromList(imgFile.content);
        }
      }
    }
    return null;
  }

  static Map<String, String> _extractArchiveFootnotes(
    Map<String, ArchiveFile> fileMap,
  ) {
    final result = <String, String>{};
    final noteIdPattern = RegExp(
      r'^(fn|ftn|footnote|endnote|rearnote|note|en|ref|nt|n)[-_:\d]',
      caseSensitive: false,
    );

    String cleanFootnoteText(XmlElement el) {
      final buf = StringBuffer();
      void walk(XmlNode n) {
        if (n is XmlText) {
          buf.write(n.value);
        } else if (n is XmlElement) {
          final tag = n.name.local.toLowerCase();
          final role = (n.getAttribute('role') ?? '').toLowerCase();
          final cls = (n.getAttribute('class') ?? '').toLowerCase();
          final epubType = _epubTypeOf(n);
          if (tag == 'script' ||
              tag == 'style' ||
              role.contains('backlink') ||
              epubType.contains('backlink') ||
              cls.contains('backlink')) {
            return;
          }
          final t = n.innerText.trim();
          if (tag == 'a' && (t == '↩' || t == '↑' || t == '↵' || t == '[↩]')) {
            return;
          }
          if (tag == 'b' || tag == 'strong') {
            buf.write('<b>');
            for (final c in n.children) {
              walk(c);
            }
            buf.write('</b>');
            return;
          }
          if (tag == 'i' || tag == 'em') {
            buf.write('<i>');
            for (final c in n.children) {
              walk(c);
            }
            buf.write('</i>');
            return;
          }
          for (final c in n.children) {
            walk(c);
          }
        }
      }

      walk(el);
      return buf
          .toString()
          .replaceAll(RegExp(r'[↩↑↵]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'<b>\s*</b>'), '')
          .replaceAll(RegExp(r'<i>\s*</i>'), '')
          .trim();
    }

    for (final entry in fileMap.entries) {
      final lower = entry.key.toLowerCase();
      if (!(lower.endsWith('.xhtml') ||
          lower.endsWith('.html') ||
          lower.endsWith('.htm'))) {
        continue;
      }
      try {
        final raw = _decodeBytes(entry.value.content);
        final doc = _parseXmlSafe(raw);
        for (final el in doc.descendants.whereType<XmlElement>()) {
          final id = el.getAttribute('id')?.trim();
          if (id == null || id.isEmpty) continue;
          final tag = el.name.local.toLowerCase();
          if (tag == 'a' || tag == 'sup' || tag == 'span') continue;

          final epubType = _epubTypeOf(el);
          final role = (el.getAttribute('role') ?? '').toLowerCase();
          final cls = (el.getAttribute('class') ?? '').toLowerCase();
          final parentCls = el.parentElement != null
              ? (el.parentElement!.getAttribute('class') ?? '').toLowerCase()
              : '';

          final isExplicitNote =
              (epubType.contains('footnote') ||
                  epubType.contains('endnote') ||
                  epubType.contains('rearnote')) &&
              !epubType.contains('noteref');
          final isAriaNote =
              role.contains('doc-footnote') || role.contains('doc-endnote');
          final isClassNote =
              cls.contains('footnote') ||
              cls.contains('endnote') ||
              parentCls.contains('footnote') ||
              parentCls.contains('endnote');
          final isIdNote = noteIdPattern.hasMatch(id);

          if (isExplicitNote || isAriaNote || isClassNote || isIdNote) {
            final text = cleanFootnoteText(el);
            if (text.isNotEmpty) {
              result['${entry.key}#$id'] = text;
              result.putIfAbsent(id, () => text);
            }
          }
        }
      } catch (_) {
        // Bỏ qua file lỗi XML lẻ tẻ, không ảnh hưởng việc đọc sách.
      }
    }
    return result;
  }

  static String _epubTypeOf(XmlElement el) {
    for (final attr in el.attributes) {
      if (attr.name.local.toLowerCase() == 'type') {
        final prefix = (attr.name.prefix ?? '').toLowerCase();
        if (prefix == 'epub' || prefix.isEmpty) {
          return attr.value.toLowerCase();
        }
      }
    }
    return '';
  }

  static bool _isStandaloneFootnoteAside(XmlElement el) {
    final tag = el.name.local.toLowerCase();
    if (tag != 'aside') return false;
    final epubType = _epubTypeOf(el);
    final role = (el.getAttribute('role') ?? '').toLowerCase();
    return epubType.contains('footnote') ||
        epubType.contains('endnote') ||
        role.contains('doc-footnote') ||
        role.contains('doc-endnote');
  }

  static EpubChapter _parseChapter({
    required int index,
    required String href,
    required String rawXml,
    required String chapterDir,
    required ArchiveFile? Function(String path) lookupFile,
    Map<String, String> allFootnotes = const {},
  }) {
    final blocks = <EpubBlock>[];
    String? headingTitle;
    String? headTitle;

    try {
      final doc = _parseXmlSafe(rawXml);
      headTitle = _firstElementText(doc, 'title');
      final body = _elementsByLocalName(doc, 'body').firstOrNull;
      final rootNode = body ?? doc.rootElement;

      _collectBlocks(
        node: rootNode,
        chapterIndex: index,
        chapterPath: href,
        chapterDir: chapterDir,
        lookupFile: lookupFile,
        allFootnotes: allFootnotes,
        outBlocks: blocks,
        onHeadingFound: (text) => headingTitle ??= text,
      );
    } catch (_) {
      // Fallback HTML parser khi file XHTML bị lỗi cú pháp XML.
      headTitle ??= _extractTitleFallback(rawXml);
      _collectBlocksFallback(
        rawHtml: rawXml,
        chapterIndex: index,
        chapterDir: chapterDir,
        lookupFile: lookupFile,
        outBlocks: blocks,
        onHeadingFound: (text) => headingTitle ??= text,
      );
    }

    final rawHtml = _buildSelfContainedHtml(
      rawXml: rawXml,
      chapterDir: chapterDir,
      lookupFile: lookupFile,
    );

    return EpubChapter(
      index: index,
      title: headingTitle ?? headTitle ?? 'Chương ${index + 1}',
      href: href,
      blocks: blocks,
      rawHtml: rawHtml,
    );
  }

  static String _mimeTypeForPath(String path) {
    final dot = path.lastIndexOf('.');
    final ext = dot >= 0 ? path.substring(dot + 1).toLowerCase() : '';
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'svg' => 'image/svg+xml',
      'bmp' => 'image/bmp',
      'woff2' => 'font/woff2',
      'woff' => 'font/woff',
      'ttf' => 'font/ttf',
      'otf' => 'font/otf',
      'css' => 'text/css',
      _ => 'application/octet-stream',
    };
  }

  static String? _dataUriForAsset(
    String baseDir,
    String rawHref,
    ArchiveFile? Function(String path) lookupFile,
  ) {
    final trimmed = rawHref.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('data:') ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('#')) {
      return null;
    }
    final resolved = _resolvePath(baseDir, trimmed);
    final file = lookupFile(resolved);
    if (file == null || file.content.isEmpty) return null;
    final mime = _mimeTypeForPath(resolved);
    return 'data:$mime;base64,${base64Encode(file.content)}';
  }

  static String _inlineCssUrls(
    String css,
    String cssDir,
    ArchiveFile? Function(String path) lookupFile,
  ) {
    return css.replaceAllMapped(
      RegExp(r'''url\(\s*(['"]?)([^'")]+)\1\s*\)''', caseSensitive: false),
      (m) {
        final target = m.group(2) ?? '';
        final dataUri = _dataUriForAsset(cssDir, target, lookupFile);
        return dataUri != null ? 'url("$dataUri")' : m.group(0)!;
      },
    );
  }

  /// Chuyển đổi chương XHTML gốc thành HTML tự chứa đầy đủ CSS, font, SVG và ảnh
  /// để WebView hiển thị nguyên bản 100% thiết kế gốc của sách.
  static String _buildSelfContainedHtml({
    required String rawXml,
    required String chapterDir,
    required ArchiveFile? Function(String path) lookupFile,
  }) {
    var html = rawXml.replaceFirst('\uFEFF', '');

    // 1. Nhúng toàn bộ <link rel="stylesheet" href="..."> vào <style>
    html = html.replaceAllMapped(
      RegExp(r'<link\b[^>]*>', caseSensitive: false),
      (m) {
        final tag = m.group(0)!;
        final isStylesheet = RegExp(
          r'''rel\s*=\s*["'][^"']*stylesheet[^"']*["']''',
          caseSensitive: false,
        ).hasMatch(tag);
        if (!isStylesheet) return tag;
        final hrefMatch = RegExp(
          r'''href\s*=\s*["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(tag);
        final href = hrefMatch?.group(1);
        if (href == null ||
            href.startsWith('http://') ||
            href.startsWith('https://')) {
          return tag;
        }
        final cssPath = _resolvePath(chapterDir, href);
        final cssFile = lookupFile(cssPath);
        if (cssFile == null) return '';
        final cssText = _inlineCssUrls(
          _decodeBytes(cssFile.content),
          _dirname(cssPath),
          lookupFile,
        );
        return '<style>\n$cssText\n</style>';
      },
    );

    // 2. Nhúng các url(...) trong thẻ <style> nội tuyến
    html = html.replaceAllMapped(
      RegExp(r'(<style\b[^>]*>)([\s\S]*?)(</style>)', caseSensitive: false),
      (m) =>
          '${m.group(1)}${_inlineCssUrls(m.group(2)!, chapterDir, lookupFile)}${m.group(3)}',
    );

    // 3. Nhúng các src="..." và xlink:href="..." / href="..." trỏ đến ảnh trong EPUB
    html = html.replaceAllMapped(
      RegExp(
        r'''\b(src|xlink:href|poster)\s*=\s*(["'])([^"']+)\2''',
        caseSensitive: false,
      ),
      (m) {
        final attr = m.group(1)!;
        final quote = m.group(2)!;
        final val = m.group(3)!;
        final dataUri = _dataUriForAsset(chapterDir, val, lookupFile);
        return dataUri != null ? '$attr=$quote$dataUri$quote' : m.group(0)!;
      },
    );

    // Xử lý <image href="..."> (SVG 2 không dùng tiền tố xlink:)
    html = html.replaceAllMapped(
      RegExp(r'<image\b[^>]*>', caseSensitive: false),
      (m) {
        final tag = m.group(0)!;
        return tag.replaceAllMapped(
          RegExp(r'''\bhref\s*=\s*(["'])([^"']+)\1''', caseSensitive: false),
          (hm) {
            final dataUri = _dataUriForAsset(
              chapterDir,
              hm.group(2)!,
              lookupFile,
            );
            return dataUri != null
                ? 'href=${hm.group(1)}$dataUri${hm.group(1)}'
                : hm.group(0)!;
          },
        );
      },
    );

    // 4. Đảm bảo có viewport meta để hiển thị sắc nét trên mọi kích thước điện thoại
    const metaTag =
        '<meta charset="utf-8"/><meta name="viewport" content="width=device-width, initial-scale=1.0"/>';
    if (RegExp(r'<head\b[^>]*>', caseSensitive: false).hasMatch(html)) {
      if (!RegExp(r'name\s*=\s*["' "'" r']viewport', caseSensitive: false)
          .hasMatch(html)) {
        html = html.replaceFirstMapped(
          RegExp(r'<head\b[^>]*>', caseSensitive: false),
          (m) => '${m.group(0)}$metaTag',
        );
      }
    } else {
      html = '<!DOCTYPE html><html><head>$metaTag</head><body>$html</body></html>';
    }

    return html;
  }

  static void _collectBlocks({
    required XmlNode node,
    required int chapterIndex,
    required String chapterPath,
    required String chapterDir,
    required ArchiveFile? Function(String path) lookupFile,
    required Map<String, String> allFootnotes,
    required List<EpubBlock> outBlocks,
    required ValueChanged<String> onHeadingFound,
  }) {
    final looseInlineBuffer = <InlineSpanRun>[];
    final looseFootnotes = <InlineFootnote>[];

    void flushLooseInline() {
      final text = looseInlineBuffer.map((r) => r.text).join().trim();
      if (text.isNotEmpty) {
        outBlocks.add(
          EpubBlock(
            id: 'ch${chapterIndex}_b${outBlocks.length}',
            type: EpubBlockType.paragraph,
            runs: List<InlineSpanRun>.of(looseInlineBuffer),
            footnotes: List<InlineFootnote>.of(looseFootnotes),
          ),
        );
      }
      looseInlineBuffer.clear();
      looseFootnotes.clear();
    }

    void addImageFromElement(XmlElement el) {
      final src = _imageSourceFromElement(el);
      if (src == null) return;
      final imgPath = _resolvePath(chapterDir, src);
      final imgFile = lookupFile(imgPath);
      if (imgFile != null && imgFile.content.isNotEmpty) {
        outBlocks.add(
          EpubBlock(
            id: 'ch${chapterIndex}_b${outBlocks.length}',
            type: EpubBlockType.image,
            imageBytes: Uint8List.fromList(imgFile.content),
            imageAlt: el.getAttribute('alt'),
          ),
        );
      }
    }

    for (final child in node.children) {
      if (child is XmlText) {
        final normalized = child.value.replaceAll(RegExp(r'\s+'), ' ');
        if (normalized.trim().isNotEmpty || looseInlineBuffer.isNotEmpty) {
          looseInlineBuffer.add(InlineSpanRun(text: normalized));
        }
        continue;
      }

      if (child is! XmlElement) continue;
      final tag = child.name.local.toLowerCase();

      if (tag == 'script' || tag == 'style' || tag == 'head' || tag == 'title') {
        continue;
      }

      // Ẩn khối <aside epub:type="footnote"> đã được đưa vào pop-up chú thích.
      if (_isStandaloneFootnoteAside(child) && allFootnotes.isNotEmpty) {
        continue;
      }

      // Thẻ ảnh độc lập hoặc SVG <image>
      if (tag == 'img' || tag == 'image') {
        flushLooseInline();
        addImageFromElement(child);
        continue;
      }

      // Tiêu đề h1..h6
      if (_headingTags.contains(tag)) {
        flushLooseInline();
        final blockFootnotes = <InlineFootnote>[];
        final runs = _extractInlineRuns(
          child,
          chapterPath: chapterPath,
          chapterDir: chapterDir,
          allFootnotes: allFootnotes,
          outFootnotes: blockFootnotes,
        );
        final text = runs.map((r) => r.text).join().trim();
        if (text.isNotEmpty) {
          onHeadingFound(text);
          outBlocks.add(
            EpubBlock(
              id: 'ch${chapterIndex}_b${outBlocks.length}',
              type: EpubBlockType.heading,
              runs: runs,
              footnotes: blockFootnotes,
            ),
          );
        }
        // Kiểm tra ảnh lồng bên trong heading (hiếm nhưng có).
        for (final desc in child.descendants.whereType<XmlElement>()) {
          final dTag = desc.name.local.toLowerCase();
          if (dTag == 'img' || dTag == 'image') addImageFromElement(desc);
        }
        continue;
      }

      // Bảng biểu <table> -> EpubBlockType.table
      if (tag == 'table') {
        flushLooseInline();
        final rows = <List<String>>[];
        for (final tr in child.descendants.whereType<XmlElement>().where(
          (e) => e.name.local.toLowerCase() == 'tr',
        )) {
          final cells = tr.children
              .whereType<XmlElement>()
              .where((e) {
                final ct = e.name.local.toLowerCase();
                return ct == 'th' || ct == 'td';
              })
              .map(
                (e) => e.innerText.replaceAll(RegExp(r'\s+'), ' ').trim(),
              )
              .toList();
          if (cells.any((c) => c.isNotEmpty)) {
            rows.add(cells);
          }
        }
        if (rows.isNotEmpty) {
          outBlocks.add(
            EpubBlock(
              id: 'ch${chapterIndex}_b${outBlocks.length}',
              type: EpubBlockType.table,
              tableRows: rows,
            ),
          );
          continue;
        }
      }

      // Trích dẫn blockquote
      if (tag == 'blockquote') {
        flushLooseInline();
        final blockFootnotes = <InlineFootnote>[];
        final runs = _extractInlineRuns(
          child,
          chapterPath: chapterPath,
          chapterDir: chapterDir,
          allFootnotes: allFootnotes,
          outFootnotes: blockFootnotes,
        );
        if (runs.any((r) => r.text.trim().isNotEmpty)) {
          outBlocks.add(
            EpubBlock(
              id: 'ch${chapterIndex}_b${outBlocks.length}',
              type: EpubBlockType.blockquote,
              runs: runs,
              footnotes: blockFootnotes,
            ),
          );
        }
        for (final desc in child.descendants.whereType<XmlElement>()) {
          final dTag = desc.name.local.toLowerCase();
          if (dTag == 'img' || dTag == 'image') addImageFromElement(desc);
        }
        continue;
      }

      // Đoạn văn bản p, li, dt, dd, pre, figcaption (phát hiện thơ ca qua class)
      if (_paragraphTags.contains(tag)) {
        flushLooseInline();
        final cls = (child.getAttribute('class') ?? '').toLowerCase();
        final isBibliography = cls.contains('bib') ||
            cls.contains('reference') ||
            cls.contains('thu-muc') ||
            cls.contains('citation');
        final isPoetry = !isBibliography &&
            (cls.contains('poem') ||
                cls.contains('poetry') ||
                cls.contains('verse') ||
                cls.contains('stanza') ||
                cls.contains('psalm'));
        // Nếu <p> chứa các ảnh lồng bên trong, hiển thị cả ảnh lẫn chữ.
        final nestedImages = child.descendants.whereType<XmlElement>().where((
          el,
        ) {
          final t = el.name.local.toLowerCase();
          return t == 'img' || t == 'image';
        }).toList();

        final blockFootnotes = <InlineFootnote>[];
        final runs = _extractInlineRuns(
          child,
          chapterPath: chapterPath,
          chapterDir: chapterDir,
          allFootnotes: allFootnotes,
          outFootnotes: blockFootnotes,
        );
        if (runs.any((r) => r.text.trim().isNotEmpty)) {
          outBlocks.add(
            EpubBlock(
              id: 'ch${chapterIndex}_b${outBlocks.length}',
              type: isBibliography
                  ? EpubBlockType.bibliography
                  : (isPoetry ? EpubBlockType.poetry : EpubBlockType.paragraph),
              runs: runs,
              footnotes: blockFootnotes,
            ),
          );
        }
        for (final imgEl in nestedImages) {
          addImageFromElement(imgEl);
        }
        continue;
      }

      // Container: đi đệ quy vào bên trong để không bao giờ bỏ sót nội dung!
      if (_containerTags.contains(tag) || _hasBlockDescendants(child)) {
        flushLooseInline();
        _collectBlocks(
          node: child,
          chapterIndex: chapterIndex,
          chapterPath: chapterPath,
          chapterDir: chapterDir,
          lookupFile: lookupFile,
          allFootnotes: allFootnotes,
          outBlocks: outBlocks,
          onHeadingFound: onHeadingFound,
        );
        continue;
      }

      // Thẻ inline nằm trực tiếp trong container (vd: <span>, <a>, <strong>, <em>)
      if (tag == 'br') {
        if (looseInlineBuffer.isNotEmpty) {
          looseInlineBuffer.add(const InlineSpanRun(text: '\n'));
        }
      } else {
        looseInlineBuffer.addAll(
          _extractInlineRunsFromElement(
            child,
            chapterPath: chapterPath,
            chapterDir: chapterDir,
            allFootnotes: allFootnotes,
            outFootnotes: looseFootnotes,
          ),
        );
      }
    }

    flushLooseInline();
  }

  static bool _hasBlockDescendants(XmlElement el) {
    for (final d in el.descendants.whereType<XmlElement>()) {
      final t = d.name.local.toLowerCase();
      if (_headingTags.contains(t) ||
          _paragraphTags.contains(t) ||
          t == 'blockquote' ||
          t == 'div' ||
          t == 'section' ||
          t == 'img' ||
          t == 'image') {
        return true;
      }
    }
    return false;
  }

  static String? _imageSourceFromElement(XmlElement el) {
    final tag = el.name.local.toLowerCase();
    if (tag == 'img') {
      final src = el.getAttribute('src')?.trim();
      return (src == null || src.isEmpty) ? null : src;
    }
    if (tag == 'image') {
      for (final attr in el.attributes) {
        final name = attr.name.local.toLowerCase();
        if (name == 'href' && attr.value.trim().isNotEmpty) {
          return attr.value.trim();
        }
      }
    }
    return null;
  }

  static (String id, String content)? _resolveFootnoteLink({
    required XmlElement anchor,
    required String chapterPath,
    required String chapterDir,
    required Map<String, String> allFootnotes,
  }) {
    final rawHref = anchor.getAttribute('href')?.trim() ?? '';
    final titleAttr =
        (anchor.getAttribute('data-footnote') ??
                anchor.getAttribute('title') ??
                '')
            .trim();
    final epubType = _epubTypeOf(anchor);
    final role = (anchor.getAttribute('role') ?? '').toLowerCase();
    final cls = (anchor.getAttribute('class') ?? '').toLowerCase();
    final parentTag = anchor.parentElement?.name.local.toLowerCase() ?? '';
    final label = anchor.innerText.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (rawHref.contains('#')) {
      final parts = rawHref.split('#');
      final filePart = parts.first.trim();
      final frag = Uri.decodeFull(parts.sublist(1).join('#')).trim();
      if (frag.isNotEmpty) {
        final targetPath = filePart.isEmpty
            ? chapterPath
            : _resolvePath(chapterDir, filePart);
        final scopedKey = '$targetPath#$frag';
        final hit = allFootnotes[scopedKey] ?? allFootnotes[frag];
        if (hit != null && hit.isNotEmpty) {
          return (scopedKey, hit);
        }
      }
    }

    final looksLikeNoteRef =
        epubType.contains('noteref') ||
        role.contains('doc-noteref') ||
        cls.contains('noteref') ||
        cls.contains('footnote') ||
        parentTag == 'sup';
    if (looksLikeNoteRef && titleAttr.isNotEmpty) {
      final syntheticId = '$chapterPath#inline_${label.hashCode}';
      return (syntheticId, titleAttr);
    }
    return null;
  }

  static List<InlineSpanRun> _extractInlineRunsFromElement(
    XmlElement element, {
    bool isBold = false,
    bool isItalic = false,
    String chapterPath = '',
    String chapterDir = '',
    Map<String, String> allFootnotes = const {},
    List<InlineFootnote>? outFootnotes,
  }) {
    final tag = element.name.local.toLowerCase();
    if (tag == 'a') {
      final resolved = _resolveFootnoteLink(
        anchor: element,
        chapterPath: chapterPath,
        chapterDir: chapterDir,
        allFootnotes: allFootnotes,
      );
      if (resolved != null) {
        final rawMarker = element.innerText.replaceAll(RegExp(r'\s+'), '').trim();
        final marker = rawMarker.isEmpty
            ? '[*]'
            : (rawMarker.startsWith('[') ? rawMarker : '[$rawMarker]');
        if (outFootnotes != null &&
            !outFootnotes.any((f) => f.id == resolved.$1)) {
          outFootnotes.add(
            InlineFootnote(
              id: resolved.$1,
              marker: marker,
              content: resolved.$2,
            ),
          );
        }
        return [
          InlineSpanRun(
            text: marker,
            isBold: true,
            isItalic: isItalic,
            footnoteId: resolved.$1,
          ),
        ];
      }
    }
    final nextBold = isBold || tag == 'strong' || tag == 'b';
    final nextItalic = isItalic || tag == 'em' || tag == 'i';
    return _extractInlineRuns(
      element,
      isBold: nextBold,
      isItalic: nextItalic,
      chapterPath: chapterPath,
      chapterDir: chapterDir,
      allFootnotes: allFootnotes,
      outFootnotes: outFootnotes,
    );
  }

  static List<InlineSpanRun> _extractInlineRuns(
    XmlNode node, {
    bool isBold = false,
    bool isItalic = false,
    String chapterPath = '',
    String chapterDir = '',
    Map<String, String> allFootnotes = const {},
    List<InlineFootnote>? outFootnotes,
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
        if (tag == 'script' || tag == 'style') continue;
        if (tag == 'br') {
          runs.add(
            InlineSpanRun(text: '\n', isBold: isBold, isItalic: isItalic),
          );
          continue;
        }
        if (tag == 'img' || tag == 'image') continue;
        runs.addAll(
          _extractInlineRunsFromElement(
            child,
            isBold: isBold,
            isItalic: isItalic,
            chapterPath: chapterPath,
            chapterDir: chapterDir,
            allFootnotes: allFootnotes,
            outFootnotes: outFootnotes,
          ),
        );
      }
    }
    return _normalizeFootnoteSpacing(runs);
  }

  /// Bảo đảm số chú thích luôn **sát vào chữ trước đó** và **chỉ có đúng 1 khoảng trắng phía sau**.
  static List<InlineSpanRun> _normalizeFootnoteSpacing(
    List<InlineSpanRun> raw,
  ) {
    if (raw.isEmpty || !raw.any((r) => r.footnoteId != null)) return raw;
    final out = List<InlineSpanRun>.of(raw);
    for (var i = 0; i < out.length; i++) {
      if (out[i].footnoteId == null) continue;
      // 1) Xoá khoảng trắng dư ngay trước số chú thích để sát vào chữ trước.
      for (var p = i - 1; p >= 0; p--) {
        if (out[p].footnoteId != null) break;
        final trimmed = out[p].text.replaceFirst(RegExp(r'[ \t\u00A0]+$'), '');
        if (trimmed != out[p].text) {
          out[p] = InlineSpanRun(
            text: trimmed,
            isBold: out[p].isBold,
            isItalic: out[p].isItalic,
          );
        }
        if (trimmed.isNotEmpty) break;
      }
      // 2) Sau số chú thích: luôn rút gọn hoặc chèn đúng 1 khoảng trắng.
      var foundNext = false;
      for (var n = i + 1; n < out.length; n++) {
        if (out[n].text.isEmpty) continue;
        if (out[n].footnoteId != null) {
          foundNext = true;
          break;
        }
        final t = out[n].text;
        if (t.startsWith('\n')) {
          foundNext = true;
          break;
        }
        final cleaned = t.replaceFirst(RegExp(r'^[ \t\u00A0]+'), '');
        if (cleaned.isEmpty) {
          out[n] = InlineSpanRun(
            text: ' ',
            isBold: out[n].isBold,
            isItalic: out[n].isItalic,
          );
        } else {
          out[n] = InlineSpanRun(
            text: ' $cleaned',
            isBold: out[n].isBold,
            isItalic: out[n].isItalic,
          );
        }
        foundNext = true;
        break;
      }
      if (!foundNext) continue;
    }
    return out.where((r) => r.text.isNotEmpty).toList();
  }

  static void _collectBlocksFallback({
    required String rawHtml,
    required int chapterIndex,
    required String chapterDir,
    required ArchiveFile? Function(String path) lookupFile,
    required List<EpubBlock> outBlocks,
    required ValueChanged<String> onHeadingFound,
  }) {
    final cleaned = rawHtml
        .replaceAll(
          RegExp(r'<head[\s\S]*?</head>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<script[\s\S]*?</script>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<style[\s\S]*?</style>', caseSensitive: false),
          ' ',
        );

    final imgRegex = RegExp(
      r'''(?:src|href)\s*=\s*["']([^"']+\.(?:jpe?g|png|webp|gif))["']''',
      caseSensitive: false,
    );
    for (final m in imgRegex.allMatches(cleaned)) {
      final src = m.group(1);
      if (src == null) continue;
      final imgFile = lookupFile(_resolvePath(chapterDir, src));
      if (imgFile != null && imgFile.content.isNotEmpty) {
        outBlocks.add(
          EpubBlock(
            id: 'ch${chapterIndex}_b${outBlocks.length}',
            type: EpubBlockType.image,
            imageBytes: Uint8List.fromList(imgFile.content),
          ),
        );
      }
    }

    final withBreaks = cleaned.replaceAll(
      RegExp(
        r'</(p|div|h[1-6]|li|blockquote|section|article|tr)>|<br\s*/?>',
        caseSensitive: false,
      ),
      '\n',
    );
    final textOnly = _replaceHtmlEntities(
      withBreaks.replaceAll(RegExp(r'<[^>]+>'), ' '),
    );
    final lines = textOnly
        .split(RegExp(r'\r?\n+'))
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty);

    for (final line in lines) {
      if (outBlocks.isEmpty) {
        onHeadingFound(line);
      }
      outBlocks.add(
        EpubBlock(
          id: 'ch${chapterIndex}_b${outBlocks.length}',
          type: EpubBlockType.paragraph,
          runs: [InlineSpanRun(text: line)],
        ),
      );
    }
  }

  static String? _extractTitleFallback(String rawHtml) {
    final m = RegExp(
      r'<title[^>]*>([\s\S]*?)</title>',
      caseSensitive: false,
    ).firstMatch(rawHtml);
    final t = m?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim();
    return (t == null || t.isEmpty) ? null : _replaceHtmlEntities(t);
  }

  static XmlDocument _parseXmlSafe(String rawXml) {
    final sanitized = _replaceHtmlEntities(
      rawXml.replaceFirst('\uFEFF', ''),
    ).replaceAll(RegExp(r'<!DOCTYPE[^>]*>', caseSensitive: false), '');
    try {
      return XmlDocument.parse(sanitized);
    } catch (_) {
      // Tự động đóng các thẻ void HTML5 hay gặp trong EPUB cũ/lỗi.
      final fixed = sanitized.replaceAllMapped(
        RegExp(
          r'<(br|hr|img|meta|link|col|input|source)(\b[^>]*?)(?<!/)>',
          caseSensitive: false,
        ),
        (m) => '<${m.group(1)}${m.group(2)}/>',
      );
      return XmlDocument.parse(fixed);
    }
  }

  static String _replaceHtmlEntities(String input) {
    return input.replaceAllMapped(RegExp(r'&([a-zA-Z]+|#\d+|#x[0-9a-fA-F]+);'), (
      match,
    ) {
      final token = match.group(1)!;
      if (token == 'amp' || token == 'lt' || token == 'gt' || token == 'quot') {
        return match.group(0)!;
      }
      if (token.startsWith('#x') || token.startsWith('#X')) {
        final code = int.tryParse(token.substring(2), radix: 16);
        return code != null ? String.fromCharCode(code) : match.group(0)!;
      }
      if (token.startsWith('#')) {
        final code = int.tryParse(token.substring(1));
        return code != null ? String.fromCharCode(code) : match.group(0)!;
      }
      return _htmlEntities[token.toLowerCase()] ?? ' ';
    });
  }

  static Iterable<XmlElement> _elementsByLocalName(
    XmlNode root,
    String localName,
  ) {
    final target = localName.toLowerCase();
    return root.descendants.whereType<XmlElement>().where(
      (e) => e.name.local.toLowerCase() == target,
    );
  }

  static String? _firstElementText(XmlDocument doc, String localName) {
    final el = _elementsByLocalName(doc, localName).firstOrNull;
    final text = el?.innerText.replaceAll(RegExp(r'\s+'), ' ').trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static String _decodeBytes(List<int> bytes) {
    return utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', '');
  }

  static bool _isImagePath(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return false;
    return _imageExtensions.contains(path.substring(dot + 1).toLowerCase());
  }

  static String _normalizePath(String raw) {
    var clean = raw.split('#').first.split('?').first.trim();
    clean = clean.replaceAll('\\', '/');
    try {
      clean = Uri.decodeFull(clean);
    } catch (_) {
      // Giữ nguyên nếu chuỗi phần trăm không hợp lệ.
    }
    return clean.replaceFirst(RegExp(r'^/+'), '');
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

class _ManifestItem {
  const _ManifestItem({
    required this.id,
    required this.href,
    required this.mediaType,
    required this.properties,
  });

  final String id;
  final String href;
  final String mediaType;
  final String properties;

  bool get isImage =>
      mediaType.startsWith('image/') || EpubParser._isImagePath(href);
}
