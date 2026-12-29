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

  String _withSafePadding(String raw) =>
      OriginalDocumentHtmlBuilder.buildInjectedHtml(
        raw: raw,
        horizontalPadding: widget.horizontalPadding,
        topPadding: widget.topPadding,
    bottomPadding: widget.bottomPadding,
    fontSize: widget.fontSize,
    lineHeight: widget.lineHeight,
    textAlignCss: widget.textAlignCss,
    backgroundColorCss: widget.backgroundColorCss,
    textColorCss: widget.textColorCss,
    accentColorCss: widget.accentColorCss,
    isPaged: widget.isPaged,
    startAtLastPage: widget.startAtLastPage,
    isListeningMode: widget.isListeningMode,
    footnotes: widget.footnotes,
  );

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

extension OriginalDocumentHtmlBuilder on OriginalDocumentView {
  /// Dựng HTML hoàn chỉnh kèm `<meta name="viewport">`, CSS dàn trang đồng nhất giữa `Cuộn` và `Lật trang`,
  /// phân trang phần cứng `translate3d` chuẩn Apple Books / Readium và bộ chỉ mục O(1) cho karaoke 60fps.
  @visibleForTesting
  static String buildInjectedHtml({
    required String raw,
    required double horizontalPadding,
    required double topPadding,
    required double bottomPadding,
    double fontSize = 17.5,
    double lineHeight = 1.68,
    String textAlignCss = 'justify',
    String backgroundColorCss = '#FBF5E8',
    String textColorCss = '#1C130A',
    String accentColorCss = '#633912',
    bool isPaged = false,
    bool startAtLastPage = false,
    bool isListeningMode = false,
    Map<String, String> footnotes = const {},
  }) {
    final hPad = horizontalPadding.round().clamp(8, 120);
    final topPad = topPadding.round().clamp(24, 220);
    final botPad = bottomPadding.round().clamp(24, 260);
    final fs = fontSize.clamp(12.0, 34.0);
    final lh = lineHeight.clamp(1.2, 2.4);
    final footnotesJson = jsonEncode(footnotes);
    const viewportMeta =
        '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no"/>';

    final pagedCss = isPaged
        ? '''
  html, body {
    width: 100% !important;
    height: 100% !important;
    margin: 0 !important;
    padding: 0 !important;
    overflow: hidden !important;
    background-color: var(--tt-bg) !important;
  }
  tt-pager#thien-thu-pager {
    display: block !important;
    position: fixed !important;
    inset: 0 !important;
    width: 100vw !important;
    height: 100vh !important;
    max-width: none !important;
    overflow: hidden !important;
    background-color: var(--tt-bg) !important;
    touch-action: pan-y;
    user-select: text;
    -webkit-user-select: text;
  }
  tt-columns#thien-thu-columns {
    display: block !important;
    box-sizing: content-box !important;
    max-width: none !important;
    height: calc(100vh - var(--tt-vpad)) !important;
    margin: var(--tt-top) 0 0 0 !important;
    padding: 0 var(--tt-hpad) !important;
    column-gap: calc(var(--tt-hpad) * 2) !important;
    column-fill: auto !important;
    overflow: visible !important;
    will-change: transform;
    -webkit-font-smoothing: antialiased;
    overflow-wrap: anywhere !important;
    word-wrap: break-word !important;
    word-break: break-word !important;
  }
  /* Đảm bảo các thẻ bao chương của EPUB (Calibre/Sigil/InDesign) tự tách cột mượt giống hệt chế độ Cuộn */
  tt-columns#thien-thu-columns > div,
  tt-columns#thien-thu-columns > section,
  tt-columns#thien-thu-columns > article,
  tt-columns#thien-thu-columns > main {
    display: block !important;
    height: auto !important;
    min-height: 0 !important;
    max-height: none !important;
    overflow: visible !important;
    margin-left: 0 !important;
    margin-right: 0 !important;
    padding-left: 0 !important;
    padding-right: 0 !important;
    break-inside: auto !important;
    page-break-inside: auto !important;
  }
  tt-columns#thien-thu-columns img,
  tt-columns#thien-thu-columns figure,
  tt-columns#thien-thu-columns svg {
    break-inside: avoid !important;
    page-break-inside: avoid !important;
    max-height: calc(100vh - var(--tt-vpad) - 24px) !important;
  }
  tt-columns#thien-thu-columns h1,
  tt-columns#thien-thu-columns h2,
  tt-columns#thien-thu-columns h3,
  tt-columns#thien-thu-columns h4 {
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
    --tt-bg: $backgroundColorCss;
    --tt-fg: $textColorCss;
    --tt-accent: $accentColorCss;
    --tt-fs: ${fs.toStringAsFixed(1)}px;
    --tt-lh: ${lh.toStringAsFixed(2)};
    --tt-align: $textAlignCss;
    --tt-hpad: ${hPad}px;
    --tt-top: ${topPad}px;
    --tt-bot: ${botPad}px;
    --tt-vpad: ${topPad + botPad}px;
  }
  *, *::before, *::after {
    box-sizing: border-box;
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

  /* Thanh nút nổi khi bôi chọn chữ: Nghe từ đây | Tham chiếu chéo | Trích dẫn */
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
  var isPaged = ${isPaged ? 'true' : 'false'};
  var startAtLastPage = ${startAtLastPage ? 'true' : 'false'};
  var lastBoundaryTime = 0;
  var isListening = ${isListeningMode ? 'true' : 'false'};
  var currentFontSize = ${fs.toStringAsFixed(1)};
  var hPad = $hPad;
  var footnoteMap = $footnotesJson;
  var activeBlockEl = null;
  var activeMarkEl = null;
  var lastMatchedNeedle = '';
  var indexedBlocks = null;
  var lastScrolledPage = -1;

  // Trạng thái phân trang chính xác (Apple Books / Readium)
  var currentPage = 0;
  var totalPages = 1;
  var pageStride = 390;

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
    var label = (anchorEl.textContent || '').trim();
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

  function getViewportWidth() {
    var pager = document.getElementById('thien-thu-pager');
    var rectW = pager ? pager.getBoundingClientRect().width : 0;
    var w = Math.round(rectW || window.innerWidth || document.documentElement.clientWidth || 360);
    return Math.max(200, w);
  }

  function applyPageTransform(animate, dragDx) {
    var cols = document.getElementById('thien-thu-columns');
    if (!cols) return;
    var dx = typeof dragDx === 'number' ? dragDx : 0;
    cols.style.transition = animate ? 'transform 250ms cubic-bezier(0.22, 1, 0.36, 1)' : 'none';
    cols.style.transform = 'translate3d(' + (-currentPage * pageStride + dx) + 'px, 0, 0)';
  }

  function measureTotalPages() {
    var cols = document.getElementById('thien-thu-columns');
    if (!cols) return 1;
    var marker = document.getElementById('tt-end-marker');
    var colsRect = cols.getBoundingClientRect();
    var byScroll = Math.max(1, Math.round(cols.scrollWidth / pageStride));
    if (marker) {
      var mRect = marker.getBoundingClientRect();
      var relRight = (mRect.right || mRect.left) - colsRect.left;
      if (relRight > 4) {
        var byMarker = Math.max(1, Math.floor((relRight - 2) / pageStride) + 1);
        return Math.max(byMarker, Math.min(byScroll, byMarker + 1) === byMarker ? byMarker : byMarker);
      }
    }
    return byScroll;
  }

  function reportPageNow() {
    if (!isPaged) return;
    totalPages = measureTotalPages();
    if (currentPage >= totalPages) {
      currentPage = Math.max(0, totalPages - 1);
      applyPageTransform(false, 0);
    }
    if (window.ThienThuPageInfo) {
      window.ThienThuPageInfo.postMessage(JSON.stringify({ page: currentPage, total: totalPages }));
    }
  }

  function updateColumnWidth(keepRatio) {
    if (!isPaged) return;
    var cols = document.getElementById('thien-thu-columns');
    if (!cols) return;
    var ratio = (keepRatio && totalPages > 1) ? (currentPage / (totalPages - 1)) : 0;
    pageStride = getViewportWidth();
    var colW = Math.max(120, pageStride - hPad * 2);
    cols.style.width = colW + 'px';
    cols.style.columnWidth = colW + 'px';
    cols.style.webkitColumnWidth = colW + 'px';
    cols.style.paddingLeft = hPad + 'px';
    cols.style.paddingRight = hPad + 'px';
    cols.style.columnGap = (hPad * 2) + 'px';
    cols.style.webkitColumnGap = (hPad * 2) + 'px';
    totalPages = measureTotalPages();
    if (keepRatio && totalPages > 1) {
      currentPage = Math.max(0, Math.min(totalPages - 1, Math.round(ratio * (totalPages - 1))));
    } else if (currentPage >= totalPages) {
      currentPage = Math.max(0, totalPages - 1);
    }
    applyPageTransform(false, 0);
    reportPageNow();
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
      updateColumnWidth(true);
      setTimeout(reportPageNow, 80);
    }
  };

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
    lastMatchedNeedle = '';
    lastScrolledPage = -1;
  }

  // Lập chỉ mục một lần bằng textContent (không ép reflow layout 4 lần/giây)
  function ensureBlockIndex() {
    if (indexedBlocks) return indexedBlocks;
    var nodes = document.querySelectorAll('p, li, blockquote, h1, h2, h3, h4, h5, h6, td, dd, dt');
    indexedBlocks = [];
    for (var i = 0; i < nodes.length; i++) {
      var t = normText(nodes[i].textContent);
      if (t) indexedBlocks.push({ el: nodes[i], txt: t });
    }
    return indexedBlocks;
  }

  function findBlockElementByText(targetText) {
    var needle = normText(targetText);
    if (!needle) return null;
    if (needle === lastMatchedNeedle && activeBlockEl && document.body.contains(activeBlockEl)) {
      return activeBlockEl;
    }
    var list = ensureBlockIndex();
    var probe = needle.slice(0, 40);
    var shortProbe = needle.slice(0, 18);
    var i;
    for (i = 0; i < list.length; i++) {
      if (list[i].txt === needle) {
        lastMatchedNeedle = needle;
        return list[i].el;
      }
    }
    for (i = 0; i < list.length; i++) {
      if (list[i].txt.indexOf(probe) >= 0) {
        lastMatchedNeedle = needle;
        return list[i].el;
      }
    }
    if (shortProbe.length >= 6) {
      for (i = 0; i < list.length; i++) {
        if (list[i].txt.indexOf(shortProbe) >= 0) {
          lastMatchedNeedle = needle;
          return list[i].el;
        }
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
      var cols = document.getElementById('thien-thu-columns');
      if (!cols) return;
      var colsLeft = cols.getBoundingClientRect().left;
      var rect = targetEl.getBoundingClientRect();
      var relLeft = rect.left - colsLeft;
      var page = Math.max(0, Math.min(totalPages - 1, Math.floor(Math.max(0, relLeft) / pageStride)));
      if (page !== currentPage && page !== lastScrolledPage) {
        lastScrolledPage = page;
        currentPage = page;
        applyPageTransform(true, 0);
        reportPageNow();
      }
    } else {
      var bRect = targetEl.getBoundingClientRect();
      var vh = window.innerHeight || 720;
      if (bRect.top < 84 || bRect.bottom > vh - 195) {
        targetEl.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }
    }
  }

  // Bôi đen đoạn + từ đang đọc theo thời gian thực (karaoke O(1) mượt 60fps)
  window.__thienThuHighlight = function(p) {
    if (!p || !p.active || !p.blockText) {
      clearAllHighlight();
      return;
    }
    clearWordMark();
    var targetEl = findBlockElementByText(p.blockText);
    if (!targetEl) return;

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

    if (typeof p.start === 'number' && typeof p.end === 'number' && p.end > p.start) {
      activeMarkEl = wrapCharRangeInEl(targetEl, p.start, p.end, !!p.isDark);
    }

    scrollElementIntoView(activeMarkEl || activeBlockEl);
  };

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
    var txt = (blockEl.textContent || '').replace(/\\s+/g, ' ').trim();
    if (!txt) return;
    var offset = (typeof clientX === 'number' && typeof clientY === 'number')
      ? getCharOffsetAtPoint(blockEl, clientX, clientY)
      : 0;
    window.ThienThuSpeak.postMessage(JSON.stringify({ text: txt, offset: offset }));
  }

  function normalizeFootnoteSpacing() {
    var anchors = document.querySelectorAll('a[epub\\:type~="noteref"], a[role="doc-noteref"], sup a, a.footnote, a.noteref');
    for (var i = 0; i < anchors.length; i++) {
      var a = anchors[i];
      var href = a.getAttribute('href') || '';
      if (!findFootnoteContent(href, a)) continue;
      var wrapper = (a.parentElement && a.parentElement.tagName && a.parentElement.tagName.toLowerCase() === 'sup')
        ? a.parentElement
        : a;
      var prev = wrapper.previousSibling;
      while (prev && prev.nodeType === 3 && prev.nodeValue.replace(/[ \\t\\u00A0]+/g, '') === '') {
        var toRm = prev;
        prev = prev.previousSibling;
        if (toRm.parentNode) toRm.parentNode.removeChild(toRm);
      }
      if (prev && prev.nodeType === 3) {
        prev.nodeValue = prev.nodeValue.replace(/[ \\t\\u00A0]+\$/, '');
      }
      a.textContent = (a.textContent || '').trim();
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
        var txt = (blockEl.textContent || '').replace(/\\s+/g, ' ').trim();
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
      if (isPaged) updateColumnWidth(true);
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
      if (isPaged) setTimeout(reportPageNow, 90);
    }
  }, { passive: true });

  // Phân trang CSS Multi-Column + translate3d chuẩn Apple Books / Readium
  function setupAppleBooksPagination() {
    normalizeFootnoteSpacing();
    ensureSelectionBar();
    indexedBlocks = null;
    if (!isPaged || !document.body) return;
    if (document.getElementById('thien-thu-pager')) return;

    var pager = document.createElement('tt-pager');
    pager.id = 'thien-thu-pager';
    var cols = document.createElement('tt-columns');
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
    var endMarker = document.createElement('span');
    endMarker.id = 'tt-end-marker';
    endMarker.style.cssText = 'display:inline-block;width:0;height:0;overflow:hidden;line-height:0;';
    cols.appendChild(endMarker);

    pager.appendChild(cols);
    document.body.appendChild(pager);
    if (bar) document.body.appendChild(bar);

    updateColumnWidth(false);

    function emitChapterBoundary(dir) {
      var now = Date.now();
      if (now - lastBoundaryTime < 420) return;
      lastBoundaryTime = now;
      if (window.ThienThuChapterBoundary) {
        window.ThienThuChapterBoundary.postMessage(dir);
      }
    }

    window.__thienThuGoToPage = function(index) {
      totalPages = measureTotalPages();
      currentPage = Math.max(0, Math.min(totalPages - 1, index));
      applyPageTransform(true, 0);
      reportPageNow();
    };

    window.__thienThuFlip = function(delta) {
      totalPages = measureTotalPages();
      var target = currentPage + delta;
      if (target >= totalPages) {
        applyPageTransform(true, 0);
        emitChapterBoundary('next');
        return;
      }
      if (target < 0) {
        applyPageTransform(true, 0);
        emitChapterBoundary('prev');
        return;
      }
      currentPage = target;
      applyPageTransform(true, 0);
      reportPageNow();
    };

    // Kéo ngón tay lật từng trang mượt 60/120fps, không bao giờ dừng lơ lửng giữa hai cột!
    var touchActive = false;
    var horizontalLocked = false;
    var verticalCancelled = false;
    var startX = 0, startY = 0, startTime = 0, lastDx = 0;
    var suppressNextClick = false;

    pager.addEventListener('touchstart', function(e) {
      if (!e.touches || e.touches.length !== 1) {
        touchActive = false;
        return;
      }
      var tbl = e.target && e.target.closest ? e.target.closest('table') : null;
      if (tbl && tbl.scrollWidth > tbl.clientWidth + 4) {
        touchActive = false;
        return;
      }
      touchActive = true;
      horizontalLocked = false;
      verticalCancelled = false;
      startX = e.touches[0].clientX;
      startY = e.touches[0].clientY;
      startTime = Date.now();
      lastDx = 0;
    }, { passive: true });

    pager.addEventListener('touchmove', function(e) {
      if (!touchActive || verticalCancelled || !e.touches || e.touches.length !== 1) return;
      var sel = window.getSelection ? window.getSelection() : null;
      if (sel && !sel.isCollapsed && String(sel).trim().length > 0) {
        touchActive = false;
        applyPageTransform(true, 0);
        return;
      }
      var dx = e.touches[0].clientX - startX;
      var dy = e.touches[0].clientY - startY;
      if (!horizontalLocked) {
        if (Math.abs(dy) > 14 && Math.abs(dy) > Math.abs(dx)) {
          verticalCancelled = true;
          return;
        }
        if (Math.abs(dx) > 10 && Math.abs(dx) >= Math.abs(dy)) {
          horizontalLocked = true;
        } else {
          return;
        }
      }
      e.preventDefault();
      lastDx = dx;
      var damped = dx;
      if ((currentPage === 0 && dx > 0) || (currentPage >= totalPages - 1 && dx < 0)) {
        damped = dx * 0.32;
      }
      applyPageTransform(false, damped);
    }, { passive: false });

    pager.addEventListener('touchend', function(e) {
      if (!touchActive) return;
      touchActive = false;
      if (!horizontalLocked) return;
      suppressNextClick = true;
      setTimeout(function() { suppressNextClick = false; }, 180);

      var dt = Math.max(1, Date.now() - startTime);
      var velocity = lastDx / dt; // px/ms
      var threshold = Math.min(84, pageStride * 0.18);
      if (lastDx < -threshold || velocity < -0.32) {
        window.__thienThuFlip(1);
      } else if (lastDx > threshold || velocity > 0.32) {
        window.__thienThuFlip(-1);
      } else {
        applyPageTransform(true, 0);
      }
    }, { passive: true });

    pager.addEventListener('touchcancel', function() {
      if (touchActive) {
        touchActive = false;
        applyPageTransform(true, 0);
      }
    }, { passive: true });

    window.__thienThuWasSwiped = function() { return suppressNextClick; };

    function landInitialPage() {
      updateColumnWidth(false);
      if (startAtLastPage) {
        currentPage = Math.max(0, totalPages - 1);
        startAtLastPage = false;
        applyPageTransform(false, 0);
      }
      reportPageNow();
    }

    var resizeTimer = null;
    window.addEventListener('resize', function() {
      clearTimeout(resizeTimer);
      resizeTimer = setTimeout(function() { updateColumnWidth(true); }, 60);
    });

    setTimeout(landInitialPage, 60);
    setTimeout(landInitialPage, 280);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', setupAppleBooksPagination);
  } else {
    setupAppleBooksPagination();
  }

  document.addEventListener('click', function(e) {
    if (window.__thienThuWasSwiped && window.__thienThuWasSwiped()) return;
    if (e.target && e.target.closest && e.target.closest('#tt-selection-bar')) return;

    var a = e.target && e.target.closest ? e.target.closest('a') : null;
    if (a) {
      var href = a.getAttribute('href') || '';
      var content = findFootnoteContent(href, a);
      if (content && window.ThienThuFootnote) {
        e.preventDefault();
        e.stopPropagation();
        var marker = (a.textContent || '*').trim();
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
      var vw = getViewportWidth();
      var x = typeof e.clientX === 'number' ? e.clientX : vw / 2;
      if (x < vw * 0.24) {
        window.__thienThuFlip(-1);
        return;
      }
      if (x > vw * 0.76) {
        window.__thienThuFlip(1);
        return;
      }
    }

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

  document.addEventListener('dblclick', function(e) {
    var block = e.target && e.target.closest ? e.target.closest('p, li, blockquote, h1, h2, h3, h4') : null;
    if (block) {
      requestSpeakFromBlock(block, e.clientX, e.clientY);
    }
  });
})();
</script>''';

    // Loại bỏ khai báo <?xml ...?> đầu tệp để WebView luôn chạy chuẩn HTML5 đồng nhất
    var cleaned = raw.replaceFirst(
      RegExp(r'^\s*<\?xml[^>]*\?>\s*', caseSensitive: false),
      '',
    );

    final headCloseMatch = RegExp(
      r'</head>',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (headCloseMatch != null) {
      // Thay thế viewport cố định của EPUB (nếu có) hoặc chèn viewport chuẩn di động để không bị co 980px!
      final existingViewport = RegExp(
        r'''<meta\b[^>]*name\s*=\s*["']viewport["'][^>]*>''',
        caseSensitive: false,
      );
      if (existingViewport.hasMatch(cleaned)) {
        cleaned = cleaned.replaceAll(existingViewport, viewportMeta);
      } else {
        cleaned = cleaned.replaceFirst(
          RegExp(r'</head>', caseSensitive: false),
          '$viewportMeta\n</head>',
        );
      }
      return cleaned.replaceFirst(
        RegExp(r'</head>', caseSensitive: false),
        '$injectedHead</head>',
      );
    }

    return '<!DOCTYPE html><html><head><meta charset="utf-8"/>'
        '$viewportMeta'
        '$injectedHead</head><body>$cleaned</body></html>';
  }
}
