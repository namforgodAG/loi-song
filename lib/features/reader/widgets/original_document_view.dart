import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// Hiển thị **toàn bộ thiết kế nguyên bản** (HTML, CSS, bảng biểu, font chữ,
/// SVG, ảnh nhúng, drop-cap...) của tệp EPUB gốc ngay trong app bằng WebView
/// với **cơ chế phân trang CSS Multi-Column kiểu Apple Books / Readium**:
/// - Chế độ **`Cuộn dọc`**: đọc mượt từ trên xuống dưới, giữ 100% bố cục gốc.
/// - Chế độ **`Lật trang` (`isPaged = true`)**: tự chia cột CSS3 ngang đúng bằng bề rộng
///   màn hình (`scroll-snap-type: x mandatory`), `break-inside: avoid` cho ảnh/bảng/trích dẫn,
///   `break-after: avoid` cho tiêu đề, chạm mép trái/phải hoặc vuốt ngang để lật từng trang.
/// - **Phóng to / thu nhỏ chữ** (`fontSize`, `lineHeight`) áp dụng tức thì qua CSS/JS
///   không reload trang + hỗ trợ **chụm/tách 2 ngón tay (pinch-to-zoom)**.
/// - **Bôi đen karaoke chạy theo từng chữ** khi đang nghe (`activeBlockText`, `activeWordRange`)
///   và tự cuộn / tự lật sang trang chứa chữ đang đọc.
/// - **Chạm hoặc chọn bất kỳ vị trí nào để nghe ngay từ đó** (`isListeningMode`, `onSpeakAtRequested`).
class OriginalDocumentView extends StatefulWidget {
  const OriginalDocumentView({
    super.key,
    required this.html,
    required this.topPadding,
    required this.bottomPadding,
    this.horizontalPadding = 22.0,
    this.fontSize = 17.5,
    this.lineHeight = 1.68,
    this.textAlignCss = 'justify',
    this.backgroundColorCss = '#FBF5E8',
    this.textColorCss = '#1C130A',
    this.accentColorCss = '#633912',
    this.isDark = false,
    this.isPaged = false,
    this.startAtLastPage = false,
    this.isListeningMode = false,
    this.activeBlockText,
    this.activeWordRange,
    this.footnotes = const {},
    this.onFootnoteTap,
    this.onPageChanged,
    this.onRequestNextChapter,
    this.onRequestPrevChapter,
    this.onTapToggleChrome,
    this.onSpeakTextRequested,
    this.onSpeakAtRequested,
    this.onCrossRefRequested,
    this.onQuoteRequested,
    this.onFontSizePinched,
  });

  final String html;
  final double topPadding;
  final double bottomPadding;
  final double horizontalPadding;
  final double fontSize;
  final double lineHeight;
  final String textAlignCss;
  final String backgroundColorCss;
  final String textColorCss;
  final String accentColorCss;
  final bool isDark;

  /// Bật phân trang CSS Multi-Column ngang giống Apple Books ngay trên EPUB gốc.
  final bool isPaged;

  /// Khi lật ngược từ trang đầu của chương sau về chương trước, mở thẳng ở **trang cuối**.
  final bool startAtLastPage;

  /// Khi đang mở thanh nghe sách, chạm 1 lần vào bất kỳ đoạn/từ nào sẽ đọc ngay từ đó.
  final bool isListeningMode;
  final String? activeBlockText;
  final (int start, int end)? activeWordRange;

  final Map<String, String> footnotes;
  final void Function(String marker, String content)? onFootnoteTap;
  final void Function(int page, int totalPages)? onPageChanged;
  final VoidCallback? onRequestNextChapter;
  final VoidCallback? onRequestPrevChapter;
  final VoidCallback? onTapToggleChrome;
  final ValueChanged<String>? onSpeakTextRequested;
  final void Function(String text, int charOffset)? onSpeakAtRequested;
  final ValueChanged<String>? onCrossRefRequested;
  final ValueChanged<String>? onQuoteRequested;
  final ValueChanged<double>? onFontSizePinched;

  /// True khi chạy trên Android/iOS có WebView gốc hoạt động.
  static bool get isSupported {
    if (kIsWeb) return false;
    final isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return isMobile && WebViewPlatform.instance != null;
  }

  @override
  State<OriginalDocumentView> createState() => _OriginalDocumentViewState();
}

class _OriginalDocumentViewState extends State<OriginalDocumentView> {
  WebViewController? _controller;
  bool _supported = false;
  bool _pageLoaded = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant OriginalDocumentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (controller == null) return;

    // Chỉ reload WebView khi đổi chương (`html`) hoặc đổi chế độ `Cuộn`/`Lật trang`.
    if (oldWidget.html != widget.html || oldWidget.isPaged != widget.isPaged) {
      _pageLoaded = false;
      controller.loadHtmlString(_withSafePadding(widget.html));
      return;
    }

    // Các thay đổi cỡ chữ, giãn dòng, lề, màu nền, chế độ nghe: cập nhật LIVE qua JS (không nháy màn hình).
    final styleChanged =
        oldWidget.fontSize != widget.fontSize ||
        oldWidget.lineHeight != widget.lineHeight ||
        oldWidget.textAlignCss != widget.textAlignCss ||
        oldWidget.horizontalPadding != widget.horizontalPadding ||
        oldWidget.backgroundColorCss != widget.backgroundColorCss ||
        oldWidget.textColorCss != widget.textColorCss ||
        oldWidget.accentColorCss != widget.accentColorCss ||
        oldWidget.topPadding != widget.topPadding ||
        oldWidget.bottomPadding != widget.bottomPadding ||
        oldWidget.isDark != widget.isDark ||
        oldWidget.isListeningMode != widget.isListeningMode;

    if (styleChanged && _pageLoaded) {
      _pushTypographyLive();
    }

    final ttsChanged =
        oldWidget.activeBlockText != widget.activeBlockText ||
        oldWidget.activeWordRange != widget.activeWordRange ||
        oldWidget.isListeningMode != widget.isListeningMode ||
        oldWidget.isDark != widget.isDark;

    if (ttsChanged && _pageLoaded) {
      _pushHighlightLive();
    }
  }

  void _pushTypographyLive() {
    final controller = _controller;
    if (controller == null) return;
    final payload = jsonEncode({
      'fontSize': widget.fontSize.clamp(12.0, 34.0),
      'lineHeight': widget.lineHeight.clamp(1.2, 2.4),
      'hPad': widget.horizontalPadding.round().clamp(8, 120),
      'topPad': widget.topPadding.round().clamp(24, 220),
      'botPad': widget.bottomPadding.round().clamp(24, 260),
      'textAlign': widget.textAlignCss,
      'bg': widget.backgroundColorCss,
      'fg': widget.textColorCss,
      'accent': widget.accentColorCss,
      'isDark': widget.isDark,
      'listening': widget.isListeningMode,
    });
    controller.runJavaScript(
      'if (window.__thienThuApplyStyle) window.__thienThuApplyStyle($payload);',
    );
  }

  void _pushHighlightLive() {
    final controller = _controller;
    if (controller == null) return;
    final blockText = widget.activeBlockText ?? '';
    final range = widget.activeWordRange;
    final payload = jsonEncode({
      'active': widget.isListeningMode && blockText.isNotEmpty,
      'blockText': blockText,
      'start': range?.$1 ?? -1,
      'end': range?.$2 ?? -1,
      'isDark': widget.isDark,
    });
    controller.runJavaScript(
      'if (window.__thienThuHighlight) window.__thienThuHighlight($payload);',
    );
  }

  void _initController() {
    if (!OriginalDocumentView.isSupported) {
      _supported = false;
      return;
    }
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..addJavaScriptChannel(
          'ThienThuFootnote',
          onMessageReceived: (msg) {
            try {
              final data = jsonDecode(msg.message) as Map<String, dynamic>;
              final marker = (data['marker'] ?? '').toString().trim();
              final content = (data['content'] ?? '').toString().trim();
              if (content.isNotEmpty) {
                widget.onFootnoteTap?.call(
                  marker.isEmpty ? '*' : marker,
                  content,
                );
              }
            } catch (_) {}
          },
        )
        ..addJavaScriptChannel(
          'ThienThuPageInfo',
          onMessageReceived: (msg) {
            try {
              final data = jsonDecode(msg.message) as Map<String, dynamic>;
              final page = (data['page'] as num?)?.toInt() ?? 0;
              final total = (data['total'] as num?)?.toInt() ?? 1;
              widget.onPageChanged?.call(page, total < 1 ? 1 : total);
            } catch (_) {}
          },
        )
        ..addJavaScriptChannel(
          'ThienThuSpeak',
          onMessageReceived: (msg) {
            try {
              final trimmed = msg.message.trim();
              if (trimmed.startsWith('{')) {
                final data = jsonDecode(trimmed) as Map<String, dynamic>;
                final text = (data['text'] ?? '').toString().trim();
                final offset = (data['offset'] as num?)?.toInt() ?? 0;
                if (text.isNotEmpty) {
                  if (widget.onSpeakAtRequested != null) {
                    widget.onSpeakAtRequested!(text, offset);
                  } else {
                    widget.onSpeakTextRequested?.call(text);
                  }
                }
                return;
              }
              if (trimmed.isNotEmpty) {
                if (widget.onSpeakAtRequested != null) {
                  widget.onSpeakAtRequested!(trimmed, 0);
                } else {
                  widget.onSpeakTextRequested?.call(trimmed);
                }
              }
            } catch (_) {}
          },
        )
        ..addJavaScriptChannel(
          'ThienThuFontSize',
          onMessageReceived: (msg) {
            final parsed = double.tryParse(msg.message.trim());
            if (parsed != null && parsed.isFinite) {
              widget.onFontSizePinched?.call(parsed.clamp(12.0, 34.0));
            }
          },
        )
        ..addJavaScriptChannel(
          'ThienThuCrossRef',
          onMessageReceived: (msg) {
            final phrase = msg.message.trim();
            if (phrase.isNotEmpty) {
              widget.onCrossRefRequested?.call(phrase);
            }
          },
        )
        ..addJavaScriptChannel(
          'ThienThuQuote',
          onMessageReceived: (msg) {
            final quote = msg.message.trim();
            if (quote.isNotEmpty) {
              widget.onQuoteRequested?.call(quote);
            }
          },
        )
        ..addJavaScriptChannel(
          'ThienThuChapterBoundary',
          onMessageReceived: (msg) {
            final dir = msg.message.trim();
            if (dir == 'next') {
              widget.onRequestNextChapter?.call();
            } else if (dir == 'prev') {
              widget.onRequestPrevChapter?.call();
            }
          },
        )
        ..addJavaScriptChannel(
          'ThienThuChrome',
          onMessageReceived: (_) => widget.onTapToggleChrome?.call(),
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              _pageLoaded = true;
              _pushTypographyLive();
              _pushHighlightLive();
            },
            onNavigationRequest: (request) {
              final url = request.url;
              if (url.contains('#')) {
                final frag = Uri.decodeComponent(url.split('#').last).trim();
                final hit = _lookupFootnoteInDart(frag);
                if (hit != null && hit.isNotEmpty) {
                  widget.onFootnoteTap?.call('[$frag]', hit);
                  return NavigationDecision.prevent;
                }
              }
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadHtmlString(_withSafePadding(widget.html));
      _controller = controller;
      _supported = true;
    } catch (_) {
      _supported = false;
    }
  }

  String? _lookupFootnoteInDart(String frag) {
    if (frag.isEmpty) return null;
    final direct = widget.footnotes[frag] ?? widget.footnotes['#$frag'];
    if (direct != null && direct.isNotEmpty) return direct;
    final suffix = '#$frag';
    for (final entry in widget.footnotes.entries) {
      if (entry.key == frag || entry.key.endsWith(suffix)) {
        return entry.value;
      }
    }
    return null;
  }

  String _withSafePadding(String raw) {
    final hPad = widget.horizontalPadding.round().clamp(8, 120);
    final topPad = widget.topPadding.round().clamp(24, 220);
    final botPad = widget.bottomPadding.round().clamp(24, 260);
    final fs = widget.fontSize.clamp(12.0, 34.0);
    final lh = widget.lineHeight.clamp(1.2, 2.4);
    final footnotesJson = jsonEncode(widget.footnotes);
    final pagedCss = widget.isPaged
        ? '''
  html, body {
    height: 100vh !important;
    margin: 0 !important;
    padding: 0 !important;
    overflow: hidden !important;
    background-color: var(--tt-bg) !important;
  }
  #thien-thu-pager {
    position: fixed;
    inset: 0;
    overflow-x: auto;
    overflow-y: hidden;
    scroll-snap-type: x mandatory;
    -webkit-overflow-scrolling: touch;
    scrollbar-width: none;
  }
  #thien-thu-pager::-webkit-scrollbar { display: none; }
  #thien-thu-columns {
    height: calc(100vh - var(--tt-vpad));
    margin-top: var(--tt-top);
    padding: 0 var(--tt-hpad);
    column-gap: calc(var(--tt-hpad) * 2);
    column-fill: auto;
    box-sizing: border-box;
    -webkit-font-smoothing: antialiased;
  }
  #thien-thu-columns img,
  #thien-thu-columns figure,
  #thien-thu-columns table,
  #thien-thu-columns blockquote,
  #thien-thu-columns pre {
    break-inside: avoid !important;
    page-break-inside: avoid !important;
  }
  #thien-thu-columns h1,
  #thien-thu-columns h2,
  #thien-thu-columns h3,
  #thien-thu-columns h4 {
    break-after: avoid !important;
    page-break-after: avoid !important;
  }
'''
        : '''
  html {
    -webkit-text-size-adjust: 100%;
    max-width: 100vw !important;
    overflow-x: hidden !important;
    box-sizing: border-box !important;
    background-color: var(--tt-bg) !important;
  }
  body {
    margin: 0 !important;
    width: 100% !important;
    max-width: 100vw !important;
    overflow-x: hidden !important;
    padding-top: var(--tt-top) !important;
    padding-bottom: var(--tt-bot) !important;
    padding-left: var(--tt-hpad) !important;
    padding-right: var(--tt-hpad) !important;
    overflow-wrap: anywhere !important;
    word-wrap: break-word !important;
    word-break: break-word !important;
  }
''';

    final injectedHead = '''
<style id="thien-thu-viewport-safe">
  :root {
    --tt-bg: ${widget.backgroundColorCss};
    --tt-fg: ${widget.textColorCss};
    --tt-accent: ${widget.accentColorCss};
    --tt-fs: ${fs.toStringAsFixed(1)}px;
    --tt-lh: ${lh.toStringAsFixed(2)};
    --tt-align: ${widget.textAlignCss};
    --tt-hpad: ${hPad}px;
    --tt-top: ${topPad}px;
    --tt-bot: ${botPad}px;
    --tt-vpad: ${topPad + botPad}px;
  }
  *, *::before, *::after {
    box-sizing: border-box !important;
  }
  html, body {
    background-color: var(--tt-bg) !important;
    color: var(--tt-fg) !important;
    font-size: var(--tt-fs) !important;
    line-height: var(--tt-lh) !important;
    -webkit-text-size-adjust: none !important;
    text-size-adjust: none !important;
  }
  $pagedCss
  p, li, div, span, blockquote, dd, dt, td, th, section, article, figcaption {
    color: var(--tt-fg) !important;
    max-width: 100% !important;
  }
  p, li, blockquote, dd, dt, td, th {
    font-size: var(--tt-fs) !important;
    line-height: var(--tt-lh) !important;
  }
  p span, li span, blockquote span, p em, p strong, p b, p i {
    font-size: inherit !important;
    line-height: inherit !important;
  }
  h1 { font-size: calc(var(--tt-fs) * 1.48) !important; line-height: 1.25 !important; }
  h2 { font-size: calc(var(--tt-fs) * 1.30) !important; line-height: 1.28 !important; }
  h3 { font-size: calc(var(--tt-fs) * 1.15) !important; line-height: 1.32 !important; }
  h4, h5, h6 { font-size: calc(var(--tt-fs) * 1.05) !important; line-height: 1.35 !important; }
  small { font-size: calc(var(--tt-fs) * 0.85) !important; }
  sup, sub { font-size: calc(var(--tt-fs) * 0.72) !important; line-height: 0 !important; }
  h1, h2, h3, h4, h5, h6 {
    color: var(--tt-fg) !important;
    max-width: 100% !important;
    overflow-wrap: break-word !important;
  }
  a, a * {
    color: var(--tt-accent) !important;
  }
  a[epub\\:type~="noteref"], a[role="doc-noteref"], sup a, a.footnote, a.noteref {
    display: inline !important;
    padding: 0 !important;
    margin: 0 !important;
    border-radius: 3px;
    font-weight: 700 !important;
    text-decoration: none !important;
    background: transparent !important;
  }
  sup {
    padding: 0 !important;
    margin: 0 !important;
    line-height: 0 !important;
    vertical-align: super !important;
  }
  p, li, blockquote { text-align: var(--tt-align) !important; }
  p { text-indent: 1.5em; margin-top: 0; margin-bottom: 0.65em; }
  h1 + p, h2 + p, h3 + p, h4 + p, h5 + p, h6 + p, p.drop, p.no-indent { text-indent: 0 !important; }
  .bibliography p, p.bibliography, p.bib-entry { padding-left: 2em !important; text-indent: -2em !important; text-align: left !important; }
  img, svg, video, canvas, figure { max-width: 100% !important; height: auto !important; }
  pre, code { white-space: pre-wrap !important; word-break: break-word !important; max-width: 100% !important; }
  table { display: block; overflow-x: auto; max-width: 100% !important; border-collapse: collapse; }

  /* Bôi đen karaoke chạy theo từng chữ khi nghe */
  .tt-block-active {
    background: rgba(245, 197, 66, 0.16) !important;
    border-radius: 8px !important;
    box-shadow: -3px 0 0 0 var(--tt-accent) !important;
    transition: background 180ms ease;
  }
  .tt-block-active.tt-dark {
    background: rgba(235, 180, 62, 0.18) !important;
  }
  mark.tt-word-active {
    background: #F5C542 !important;
    color: #111110 !important;
    border-radius: 4px !important;
    padding: 0 2px !important;
    font-weight: 700 !important;
  }
  mark.tt-word-active.tt-dark {
    background: #E0A82E !important;
    color: #111110 !important;
  }

  /* Thanh nút nổi khi bôi chọn chữ: Nghe từ đây | Tham chiếu chéo */
  #tt-selection-bar {
    position: fixed;
    left: 50%;
    transform: translateX(-50%);
    bottom: 20px;
    z-index: 99999;
    display: none;
    align-items: center;
    gap: 2px;
    padding: 4px;
    border-radius: 999px;
    background: var(--tt-accent);
    box-shadow: 0 8px 24px rgba(0, 0, 0, 0.30);
    white-space: nowrap;
  }
  #tt-selection-bar button {
    padding: 7px 13px;
    border-radius: 999px;
    background: transparent;
    color: #FFFFFF !important;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    font-size: 12.5px !important;
    font-weight: 700;
    border: none;
    cursor: pointer;
    white-space: nowrap;
  }
  #tt-selection-bar .tt-sep {
    width: 1px;
    height: 18px;
    background: rgba(255, 255, 255, 0.32);
    display: inline-block;
  }
</style>
<script id="thien-thu-apple-books-bridge">
(function() {
  var isPaged = ${widget.isPaged ? 'true' : 'false'};
  var startAtLastPage = ${widget.startAtLastPage ? 'true' : 'false'};
  var lastBoundaryTime = 0;
  var isListening = ${widget.isListeningMode ? 'true' : 'false'};
  var currentFontSize = ${fs.toStringAsFixed(1)};
  var hPad = $hPad;
  var footnoteMap = $footnotesJson;
  var activeBlockEl = null;
  var activeMarkEl = null;
  var lastScrolledBlockEl = null;
  var lastScrolledPage = -1;

  function normText(s) {
    return (s || '').toLowerCase().replace(/\\s+/g, ' ').trim();
  }

  function cleanNoteText(text) {
    return (text || '').replace(/[↩↑↵]/g, ' ').replace(/\\s+/g, ' ').trim();
  }

  function extractSafeFootnoteHtml(root) {
    var out = '';
    function walk(node) {
      if (!node) return;
      if (node.nodeType === 3) {
        out += node.nodeValue || '';
        return;
      }
      if (node.nodeType !== 1) return;
      var tag = (node.tagName || '').toLowerCase();
      if (tag === 'script' || tag === 'style') return;
      var role = (node.getAttribute('role') || '').toLowerCase();
      var epubType = (node.getAttribute('epub:type') || '').toLowerCase();
      var cls = (node.className || '').toLowerCase();
      if (role.indexOf('backlink') >= 0 || epubType.indexOf('backlink') >= 0 || cls.indexOf('backlink') >= 0) return;
      if (tag === 'a') {
        var at = (node.textContent || '').trim();
        if (at === '↩' || at === '↑' || at === '↵' || at === '[↩]') return;
      }
      var isB = tag === 'b' || tag === 'strong';
      var isI = tag === 'i' || tag === 'em';
      if (isB) out += '<b>';
      if (isI) out += '<i>';
      for (var i = 0; i < node.childNodes.length; i++) walk(node.childNodes[i]);
      if (isI) out += '</i>';
      if (isB) out += '</b>';
    }
    walk(root);
    return cleanNoteText(out).replace(/<b>\\s*<\\/b>/g, '').replace(/<i>\\s*<\\/i>/g, '');
  }

  function findFootnoteContent(href, anchorEl) {
    if (!href) return null;
    var hashIdx = href.indexOf('#');
    var frag = hashIdx >= 0 ? decodeURIComponent(href.slice(hashIdx + 1)).trim() : '';
    var epubType = (anchorEl.getAttribute('epub:type') || anchorEl.getAttribute('role') || '').toLowerCase();
    var cls = ((anchorEl.className || '') + ' ' + ((anchorEl.parentElement && anchorEl.parentElement.className) || '')).toLowerCase();
    var inSup = !!(anchorEl.closest && anchorEl.closest('sup'));
    var label = (anchorEl.innerText || anchorEl.textContent || '').trim();
    var looksLikeNoteMarker = inSup ||
      epubType.indexOf('noteref') >= 0 ||
      cls.indexOf('footnote') >= 0 ||
      cls.indexOf('noteref') >= 0 ||
      cls.indexOf('endnote') >= 0 ||
      /^(fn|ftn|note|footnote|endnote|en|ref|nt)/i.test(frag) ||
      (/^\\[?\\d+\\]?\$|^[*†‡§¹²³⁴⁵⁶⁷⁸⁹⁰]+\$/.test(label) && hashIdx >= 0);

    if (frag) {
      if (footnoteMap[frag]) return footnoteMap[frag];
      for (var k in footnoteMap) {
        if (k === frag || k.slice(-(frag.length + 1)) === '#' + frag) {
          return footnoteMap[k];
        }
      }
      var target = document.getElementById(frag);
      if (target && looksLikeNoteMarker) {
        var txt = extractSafeFootnoteHtml(target);
        if (txt) return txt;
      }
    }
    var titleAttr = anchorEl.getAttribute('title') || anchorEl.getAttribute('data-footnote');
    if (looksLikeNoteMarker && titleAttr) return cleanNoteText(titleAttr);
    return null;
  }

  function updateColumnWidth() {
    if (!isPaged) return;
    var cols = document.getElementById('thien-thu-columns');
    if (!cols) return;
    var vw = window.innerWidth || 390;
    var colW = Math.max(120, vw - hPad * 2);
    cols.style.columnWidth = colW + 'px';
    cols.style.webkitColumnWidth = colW + 'px';
  }

  function reportPageNow() {
    if (!isPaged) return;
    var pager = document.getElementById('thien-thu-pager');
    var cols = document.getElementById('thien-thu-columns');
    if (!pager || !cols) return;
    var vw = Math.max(1, window.innerWidth || 390);
    var total = Math.max(1, Math.round(cols.scrollWidth / vw));
    var page = Math.max(0, Math.min(total - 1, Math.round(pager.scrollLeft / vw)));
    if (window.ThienThuPageInfo) {
      window.ThienThuPageInfo.postMessage(JSON.stringify({ page: page, total: total }));
    }
  }

  // Cập nhật cỡ chữ, giãn dòng, lề, màu nền LIVE (không reload WebView)
  window.__thienThuApplyStyle = function(p) {
    if (!p) return;
    var root = document.documentElement.style;
    if (typeof p.fontSize === 'number') {
      currentFontSize = p.fontSize;
      root.setProperty('--tt-fs', p.fontSize.toFixed(1) + 'px');
    }
    if (typeof p.lineHeight === 'number') {
      root.setProperty('--tt-lh', p.lineHeight.toFixed(2));
    }
    if (typeof p.hPad === 'number') {
      hPad = p.hPad;
      root.setProperty('--tt-hpad', p.hPad + 'px');
    }
    if (typeof p.topPad === 'number') root.setProperty('--tt-top', p.topPad + 'px');
    if (typeof p.botPad === 'number') {
      root.setProperty('--tt-bot', p.botPad + 'px');
      if (typeof p.topPad === 'number') {
        root.setProperty('--tt-vpad', (p.topPad + p.botPad) + 'px');
      }
    }
    if (p.textAlign) root.setProperty('--tt-align', p.textAlign);
    if (p.bg) root.setProperty('--tt-bg', p.bg);
    if (p.fg) root.setProperty('--tt-fg', p.fg);
    if (p.accent) root.setProperty('--tt-accent', p.accent);
    if (typeof p.listening === 'boolean') isListening = p.listening;
    if (isPaged) {
      updateColumnWidth();
      setTimeout(reportPageNow, 90);
    }
  };

  // Xóa mark karaoke cũ mà không làm hỏng DOM/chú thích
  function clearWordMark() {
    if (activeMarkEl && activeMarkEl.parentNode) {
      var parent = activeMarkEl.parentNode;
      while (activeMarkEl.firstChild) {
        parent.insertBefore(activeMarkEl.firstChild, activeMarkEl);
      }
      parent.removeChild(activeMarkEl);
      parent.normalize();
    }
    activeMarkEl = null;
  }

  function clearAllHighlight() {
    clearWordMark();
    if (activeBlockEl) {
      activeBlockEl.classList.remove('tt-block-active', 'tt-dark');
      activeBlockEl = null;
    }
    lastScrolledBlockEl = null;
    lastScrolledPage = -1;
  }

  function findBlockElementByText(targetText) {
    var needle = normText(targetText);
    if (!needle) return null;
    var probe = needle.slice(0, 40);
    var shortProbe = needle.slice(0, 18);
    var nodes = document.querySelectorAll('p, li, blockquote, h1, h2, h3, h4, h5, h6, td, dd, dt');
    var i, txt;
    for (i = 0; i < nodes.length; i++) {
      txt = normText(nodes[i].innerText || nodes[i].textContent);
      if (txt === needle) return nodes[i];
    }
    for (i = 0; i < nodes.length; i++) {
      txt = normText(nodes[i].innerText || nodes[i].textContent);
      if (txt.indexOf(probe) >= 0) return nodes[i];
    }
    if (shortProbe.length >= 6) {
      for (i = 0; i < nodes.length; i++) {
        txt = normText(nodes[i].innerText || nodes[i].textContent);
        if (txt.indexOf(shortProbe) >= 0) return nodes[i];
      }
    }
    return null;
  }

  function wrapCharRangeInEl(el, start, end, isDark) {
    if (!el || start < 0 || end <= start) return null;
    var walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, null, false);
    var pos = 0;
    var node;
    while ((node = walker.nextNode())) {
      var len = node.nodeValue ? node.nodeValue.length : 0;
      if (len === 0) continue;
      if (pos + len > start) {
        var localStart = Math.max(0, start - pos);
        var localEnd = Math.min(len, end - pos);
        if (localEnd > localStart) {
          try {
            var r = document.createRange();
            r.setStart(node, localStart);
            r.setEnd(node, localEnd);
            var mark = document.createElement('mark');
            mark.className = isDark ? 'tt-word-active tt-dark' : 'tt-word-active';
            r.surroundContents(mark);
            return mark;
          } catch (err) {
            return null;
          }
        }
        return null;
      }
      pos += len;
    }
    return null;
  }

  function scrollElementIntoView(targetEl) {
    if (!targetEl) return;
    if (isPaged) {
      var pager = document.getElementById('thien-thu-pager');
      if (!pager) return;
      var vw = Math.max(1, window.innerWidth || 390);
      var rect = targetEl.getBoundingClientRect();
      var absLeft = rect.left + pager.scrollLeft;
      var page = Math.max(0, Math.floor(absLeft / vw));
      if (page !== lastScrolledPage) {
        lastScrolledPage = page;
        pager.scrollTo({ left: page * vw, behavior: 'smooth' });
        setTimeout(reportPageNow, 300);
      }
    } else {
      var bRect = targetEl.getBoundingClientRect();
      var vh = window.innerHeight || 720;
      if (bRect.top < 90 || bRect.bottom > vh - 190) {
        targetEl.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }
    }
  }

  // Bôi đen đoạn + từ đang đọc theo thời gian thực (karaoke)
  window.__thienThuHighlight = function(p) {
    if (!p || !p.active || !p.blockText) {
      clearAllHighlight();
      return;
    }
    var targetEl = findBlockElementByText(p.blockText);
    if (!targetEl) {
      clearWordMark();
      return;
    }
    if (activeBlockEl !== targetEl) {
      if (activeBlockEl) activeBlockEl.classList.remove('tt-block-active', 'tt-dark');
      activeBlockEl = targetEl;
      activeBlockEl.classList.add('tt-block-active');
      if (p.isDark) activeBlockEl.classList.add('tt-dark');
    } else if (p.isDark) {
      activeBlockEl.classList.add('tt-dark');
    } else {
      activeBlockEl.classList.remove('tt-dark');
    }

    clearWordMark();
    if (typeof p.start === 'number' && typeof p.end === 'number' && p.end > p.start) {
      activeMarkEl = wrapCharRangeInEl(targetEl, p.start, p.end, !!p.isDark);
    }

    var focusEl = activeMarkEl || activeBlockEl;
    if (isPaged) {
      scrollElementIntoView(focusEl);
    } else if (lastScrolledBlockEl !== targetEl || activeMarkEl) {
      lastScrolledBlockEl = targetEl;
      scrollElementIntoView(focusEl);
    }
  };

  // Tính vị trí ký tự (charOffset) ngay tại điểm tay người dùng chạm trong đoạn văn
  function getCharOffsetAtPoint(blockEl, clientX, clientY) {
    try {
      var node = null, off = 0;
      if (document.caretRangeFromPoint) {
        var rng = document.caretRangeFromPoint(clientX, clientY);
        if (rng) { node = rng.startContainer; off = rng.startOffset; }
      } else if (document.caretPositionFromPoint) {
        var pos = document.caretPositionFromPoint(clientX, clientY);
        if (pos) { node = pos.offsetNode; off = pos.offset; }
      }
      if (!node || !blockEl.contains(node)) return 0;
      var pre = document.createRange();
      pre.selectNodeContents(blockEl);
      pre.setEnd(node, off);
      return pre.toString().length;
    } catch (err) {
      return 0;
    }
  }

  function requestSpeakFromBlock(blockEl, clientX, clientY) {
    if (!blockEl || !window.ThienThuSpeak) return;
    var txt = (blockEl.innerText || blockEl.textContent || '').replace(/\\s+/g, ' ').trim();
    if (!txt) return;
    var offset = (typeof clientX === 'number' && typeof clientY === 'number')
      ? getCharOffsetAtPoint(blockEl, clientX, clientY)
      : 0;
    window.ThienThuSpeak.postMessage(JSON.stringify({ text: txt, offset: offset }));
  }

  // Chuẩn hoá khoảng trắng quanh số chú thích: sát chữ trước, đúng 1 khoảng trắng sau.
  function normalizeFootnoteSpacing() {
    var anchors = document.querySelectorAll('a[epub\\:type~="noteref"], a[role="doc-noteref"], sup a, a.footnote, a.noteref');
    for (var i = 0; i < anchors.length; i++) {
      var a = anchors[i];
      var href = a.getAttribute('href') || '';
      if (!findFootnoteContent(href, a)) continue;
      var wrapper = (a.parentElement && a.parentElement.tagName && a.parentElement.tagName.toLowerCase() === 'sup')
        ? a.parentElement
        : a;
      // Bỏ khoảng trắng dư ngay trước số chú thích
      var prev = wrapper.previousSibling;
      while (prev && prev.nodeType === 3 && prev.nodeValue.replace(/[ \\t\\u00A0]+/g, '') === '') {
        var toRm = prev;
        prev = prev.previousSibling;
        if (toRm.parentNode) toRm.parentNode.removeChild(toRm);
      }
      if (prev && prev.nodeType === 3) {
        prev.nodeValue = prev.nodeValue.replace(/[ \\t\\u00A0]+\$/, '');
      }
      // Bỏ khoảng trắng bên trong đầu/cuối thẻ chú thích
      a.textContent = (a.textContent || '').trim();
      // Đảm bảo phía sau chỉ có đúng 1 khoảng trắng (nếu có chữ theo sau)
      var next = wrapper.nextSibling;
      if (next && next.nodeType === 3) {
        if (next.nodeValue.indexOf('\\n') !== 0) {
          var rest = next.nodeValue.replace(/^[ \\t\\u00A0]+/, '');
          next.nodeValue = rest.length > 0 ? ' ' + rest : ' ';
        }
      } else if (next && wrapper.parentNode) {
        wrapper.parentNode.insertBefore(document.createTextNode(' '), next);
      }
    }
  }

  // Thanh nút nổi khi bôi chọn chữ: "🎧 Nghe từ đây" | "📚 Tham chiếu chéo"
  function ensureSelectionBar() {
    var bar = document.getElementById('tt-selection-bar');
    if (bar) return bar;
    bar = document.createElement('div');
    bar.id = 'tt-selection-bar';

    var btnSpeak = document.createElement('button');
    btnSpeak.type = 'button';
    btnSpeak.textContent = '🎧 Nghe';
    btnSpeak.addEventListener('click', function(e) {
      e.preventDefault();
      e.stopPropagation();
      var sel = window.getSelection ? window.getSelection() : null;
      if (!sel || sel.rangeCount === 0) return;
      var r = sel.getRangeAt(0);
      var container = r.startContainer.nodeType === 1 ? r.startContainer : r.startContainer.parentElement;
      var blockEl = container && container.closest ? container.closest('p, li, blockquote, h1, h2, h3, h4, td, dd, dt') : null;
      if (blockEl && window.ThienThuSpeak) {
        var pre = document.createRange();
        pre.selectNodeContents(blockEl);
        pre.setEnd(r.startContainer, r.startOffset);
        var txt = (blockEl.innerText || blockEl.textContent || '').replace(/\\s+/g, ' ').trim();
        var off = pre.toString().length;
        window.ThienThuSpeak.postMessage(JSON.stringify({ text: txt, offset: off }));
      } else if (window.ThienThuSpeak) {
        var selTxt = String(sel).replace(/\\s+/g, ' ').trim();
        if (selTxt) window.ThienThuSpeak.postMessage(JSON.stringify({ text: selTxt, offset: 0 }));
      }
      bar.style.display = 'none';
      if (sel) sel.removeAllRanges();
    });

    var sep1 = document.createElement('span');
    sep1.className = 'tt-sep';

    var btnRef = document.createElement('button');
    btnRef.type = 'button';
    btnRef.textContent = '📚 Tham chiếu';
    btnRef.addEventListener('click', function(e) {
      e.preventDefault();
      e.stopPropagation();
      var sel = window.getSelection ? window.getSelection() : null;
      var phrase = sel ? String(sel).replace(/\\s+/g, ' ').trim() : '';
      if (phrase && window.ThienThuCrossRef) {
        window.ThienThuCrossRef.postMessage(phrase);
      }
      bar.style.display = 'none';
      if (sel) sel.removeAllRanges();
    });

    var sep2 = document.createElement('span');
    sep2.className = 'tt-sep';

    var btnQuote = document.createElement('button');
    btnQuote.type = 'button';
    btnQuote.textContent = '✨ Trích dẫn';
    btnQuote.addEventListener('click', function(e) {
      e.preventDefault();
      e.stopPropagation();
      var sel = window.getSelection ? window.getSelection() : null;
      var quote = sel ? String(sel).replace(/\\s+/g, ' ').trim() : '';
      if (quote && window.ThienThuQuote) {
        window.ThienThuQuote.postMessage(quote);
      }
      bar.style.display = 'none';
      if (sel) sel.removeAllRanges();
    });

    bar.appendChild(btnSpeak);
    bar.appendChild(sep1);
    bar.appendChild(btnRef);
    bar.appendChild(sep2);
    bar.appendChild(btnQuote);
    document.body.appendChild(bar);
    return bar;
  }

  var selTimer = null;
  document.addEventListener('selectionchange', function() {
    clearTimeout(selTimer);
    selTimer = setTimeout(function() {
      var bar = document.getElementById('tt-selection-bar');
      var sel = window.getSelection ? String(window.getSelection()).trim() : '';
      if (sel.length > 0 && document.body) {
        ensureSelectionBar().style.display = 'flex';
      } else if (bar) {
        bar.style.display = 'none';
      }
    }, 120);
  });

  // Chụm/tách 2 ngón tay để phóng to / thu nhỏ cỡ chữ mượt mà
  var pinchStartDist = 0;
  var pinchStartSize = currentFontSize;
  var pinchLastSent = currentFontSize;
  function touchDist(t) {
    var dx = t[0].clientX - t[1].clientX;
    var dy = t[0].clientY - t[1].clientY;
    return Math.sqrt(dx * dx + dy * dy);
  }
  document.addEventListener('touchstart', function(e) {
    if (e.touches && e.touches.length === 2) {
      pinchStartDist = touchDist(e.touches);
      pinchStartSize = currentFontSize;
    }
  }, { passive: true });
  document.addEventListener('touchmove', function(e) {
    if (e.touches && e.touches.length === 2 && pinchStartDist > 20) {
      e.preventDefault();
      var scale = touchDist(e.touches) / pinchStartDist;
      var nextSize = Math.max(12, Math.min(34, pinchStartSize * scale));
      currentFontSize = nextSize;
      document.documentElement.style.setProperty('--tt-fs', nextSize.toFixed(1) + 'px');
      if (isPaged) updateColumnWidth();
    }
  }, { passive: false });
  document.addEventListener('touchend', function(e) {
    if (pinchStartDist > 0 && (!e.touches || e.touches.length < 2)) {
      pinchStartDist = 0;
      if (Math.abs(currentFontSize - pinchLastSent) >= 0.4) {
        pinchLastSent = Math.round(currentFontSize * 2) / 2;
        if (window.ThienThuFontSize) {
          window.ThienThuFontSize.postMessage(String(pinchLastSent));
        }
      }
      if (isPaged) setTimeout(reportPageNow, 120);
    }
  }, { passive: true });

  // Phân trang CSS Multi-Column kiểu Apple Books / Readium
  function setupAppleBooksPagination() {
    normalizeFootnoteSpacing();
    ensureSelectionBar();
    if (!isPaged || !document.body) return;
    if (document.getElementById('thien-thu-pager')) return;

    var pager = document.createElement('div');
    pager.id = 'thien-thu-pager';
    var cols = document.createElement('div');
    cols.id = 'thien-thu-columns';

    var bar = document.getElementById('tt-selection-bar');
    while (document.body.firstChild) {
      var child = document.body.firstChild;
      if (child === bar) {
        document.body.removeChild(child);
        continue;
      }
      cols.appendChild(child);
    }
    pager.appendChild(cols);
    document.body.appendChild(pager);
    if (bar) document.body.appendChild(bar);

    updateColumnWidth();

    var snapTimer = null;
    pager.addEventListener('scroll', function() {
      clearTimeout(snapTimer);
      snapTimer = setTimeout(reportPageNow, 90);
    }, { passive: true });

    function emitChapterBoundary(dir) {
      var now = Date.now();
      if (now - lastBoundaryTime < 450) return;
      lastBoundaryTime = now;
      if (window.ThienThuChapterBoundary) {
        window.ThienThuChapterBoundary.postMessage(dir);
      }
    }

    // Vuốt ngang quá mép trang đầu / cuối của chương -> lật xuyên sang chương trước / chương sau!
    var swipeStartX = 0, swipeStartY = 0, swipeStartPage = 0, swipeTotalPages = 1;
    pager.addEventListener('touchstart', function(e) {
      if (!e.touches || e.touches.length !== 1) return;
      var vw = Math.max(1, window.innerWidth || 390);
      swipeStartX = e.touches[0].clientX;
      swipeStartY = e.touches[0].clientY;
      swipeTotalPages = Math.max(1, Math.round(cols.scrollWidth / vw));
      swipeStartPage = Math.max(0, Math.min(swipeTotalPages - 1, Math.round(pager.scrollLeft / vw)));
    }, { passive: true });
    pager.addEventListener('touchend', function(e) {
      if (!e.changedTouches || e.changedTouches.length !== 1) return;
      var dx = e.changedTouches[0].clientX - swipeStartX;
      var dy = e.changedTouches[0].clientY - swipeStartY;
      if (Math.abs(dx) > 42 && Math.abs(dx) > Math.abs(dy) * 1.35) {
        if (dx < 0 && swipeStartPage >= swipeTotalPages - 1) {
          emitChapterBoundary('next');
        } else if (dx > 0 && swipeStartPage <= 0) {
          emitChapterBoundary('prev');
        }
      }
    }, { passive: true });

    window.__thienThuGoToPage = function(index) {
      var vw = Math.max(1, window.innerWidth || 390);
      pager.scrollTo({ left: Math.max(0, index) * vw, behavior: 'smooth' });
    };
    window.__thienThuFlip = function(delta) {
      var vw = Math.max(1, window.innerWidth || 390);
      var total = Math.max(1, Math.round(cols.scrollWidth / vw));
      var cur = Math.max(0, Math.min(total - 1, Math.round(pager.scrollLeft / vw)));
      var target = cur + delta;
      if (target >= total) {
        emitChapterBoundary('next');
        return;
      }
      if (target < 0) {
        emitChapterBoundary('prev');
        return;
      }
      pager.scrollTo({ left: target * vw, behavior: 'smooth' });
    };

    function landInitialPage() {
      if (startAtLastPage) {
        var vw = Math.max(1, window.innerWidth || 390);
        var total = Math.max(1, Math.round(cols.scrollWidth / vw));
        pager.scrollLeft = Math.max(0, total - 1) * vw;
        startAtLastPage = false;
      }
      reportPageNow();
    }

    setTimeout(landInitialPage, 120);
    setTimeout(landInitialPage, 460);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', setupAppleBooksPagination);
  } else {
    setupAppleBooksPagination();
  }

  document.addEventListener('click', function(e) {
    if (e.target && e.target.closest && e.target.closest('#tt-selection-bar')) return;

    var a = e.target && e.target.closest ? e.target.closest('a') : null;
    if (a) {
      var href = a.getAttribute('href') || '';
      var content = findFootnoteContent(href, a);
      if (content && window.ThienThuFootnote) {
        e.preventDefault();
        e.stopPropagation();
        var marker = (a.innerText || a.textContent || '*').trim();
        window.ThienThuFootnote.postMessage(JSON.stringify({
          marker: marker,
          content: content
        }));
        return false;
      }
      return;
    }

    var sel = window.getSelection ? String(window.getSelection()).trim() : '';
    if (sel) return;

    if (isPaged && window.__thienThuFlip) {
      var vw = window.innerWidth || 390;
      var x = e.clientX || vw / 2;
      if (x < vw * 0.24) {
        window.__thienThuFlip(-1);
        return;
      }
      if (x > vw * 0.76) {
        window.__thienThuFlip(1);
        return;
      }
    }

    // Khi đang nghe sách: chạm 1 lần vào bất kỳ đoạn/chữ nào -> đọc ngay từ đúng chỗ đó!
    if (isListening && window.ThienThuSpeak) {
      var block = e.target && e.target.closest ? e.target.closest('p, li, blockquote, h1, h2, h3, h4, td, dd, dt') : null;
      if (block) {
        requestSpeakFromBlock(block, e.clientX, e.clientY);
        return;
      }
    }

    if (window.ThienThuChrome) {
      window.ThienThuChrome.postMessage('toggle');
    }
  }, true);

  // Nhấn đúp vào đoạn văn để nghe ngay từ đúng từ đó (cả khi thanh nghe chưa mở)
  document.addEventListener('dblclick', function(e) {
    var block = e.target && e.target.closest ? e.target.closest('p, li, blockquote, h1, h2, h3, h4') : null;
    if (block) {
      requestSpeakFromBlock(block, e.clientX, e.clientY);
    }
  });
})();
</script>''';
    if (raw.contains('</head>')) {
      return raw.replaceFirst('</head>', '$injectedHead</head>');
    }
    return '<!DOCTYPE html><html><head><meta charset="utf-8"/>'
        '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no"/>'
        '$injectedHead</head><body>$raw</body></html>';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (_supported && _controller != null) {
      return WebViewWidget(controller: _controller!);
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(
          'Chế độ hiển thị nguyên bản (HTML/CSS gốc) hoạt động đầy đủ trên Android và iOS.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
        ),
      ),
    );
  }
}
