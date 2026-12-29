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
/// - Chống tràn lề tuyệt đối (`box-sizing: border-box`, `overflow-x: hidden`, `horizontalPadding`).
/// - Chặn hành vi nhảy trang khi bấm vào số chú thích (`<a href="#fn...">`) và bật pop-up kính mờ ngay tại chỗ.
class OriginalDocumentView extends StatefulWidget {
  const OriginalDocumentView({
    super.key,
    required this.html,
    required this.topPadding,
    required this.bottomPadding,
    this.horizontalPadding = 22.0,
    this.textAlignCss = 'justify',
    this.backgroundColorCss = '#FBF5E8',
    this.textColorCss = '#1C130A',
    this.accentColorCss = '#633912',
    this.isPaged = false,
    this.footnotes = const {},
    this.onFootnoteTap,
    this.onPageChanged,
    this.onTapToggleChrome,
    this.onSpeakTextRequested,
  });

  final String html;
  final double topPadding;
  final double bottomPadding;
  final double horizontalPadding;
  final String textAlignCss;
  final String backgroundColorCss;
  final String textColorCss;
  final String accentColorCss;

  /// Bật phân trang CSS Multi-Column ngang giống Apple Books ngay trên EPUB gốc.
  final bool isPaged;
  final Map<String, String> footnotes;
  final void Function(String marker, String content)? onFootnoteTap;
  final void Function(int page, int totalPages)? onPageChanged;
  final VoidCallback? onTapToggleChrome;
  final ValueChanged<String>? onSpeakTextRequested;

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

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant OriginalDocumentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.html != widget.html ||
            oldWidget.textAlignCss != widget.textAlignCss ||
            oldWidget.horizontalPadding != widget.horizontalPadding ||
            oldWidget.backgroundColorCss != widget.backgroundColorCss ||
            oldWidget.textColorCss != widget.textColorCss ||
            oldWidget.topPadding != widget.topPadding ||
            oldWidget.bottomPadding != widget.bottomPadding ||
            oldWidget.isPaged != widget.isPaged) &&
        _controller != null) {
      _controller!.loadHtmlString(_withSafePadding(widget.html));
    }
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
            final text = msg.message.trim();
            if (text.isNotEmpty) {
              widget.onSpeakTextRequested?.call(text);
            }
          },
        )
        ..addJavaScriptChannel(
          'ThienThuChrome',
          onMessageReceived: (_) => widget.onTapToggleChrome?.call(),
        )
        ..setNavigationDelegate(
          NavigationDelegate(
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
    final footnotesJson = jsonEncode(widget.footnotes);
    final pagedCss = widget.isPaged
        ? '''
  html, body {
    height: 100vh !important;
    margin: 0 !important;
    padding: 0 !important;
    overflow: hidden !important;
    background-color: ${widget.backgroundColorCss} !important;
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
    height: calc(100vh - ${topPad + botPad}px);
    margin-top: ${topPad}px;
    padding: 0 ${hPad}px;
    column-gap: ${hPad * 2}px;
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
    background-color: ${widget.backgroundColorCss} !important;
  }
  body {
    margin: 0 !important;
    width: 100% !important;
    max-width: 100vw !important;
    overflow-x: hidden !important;
    padding-top: ${topPad}px !important;
    padding-bottom: ${botPad}px !important;
    padding-left: ${hPad}px !important;
    padding-right: ${hPad}px !important;
    overflow-wrap: anywhere !important;
    word-wrap: break-word !important;
    word-break: break-word !important;
  }
''';

    final injectedHead = '''
<style id="thien-thu-viewport-safe">
  *, *::before, *::after {
    box-sizing: border-box !important;
  }
  body {
    background-color: ${widget.backgroundColorCss} !important;
    color: ${widget.textColorCss} !important;
    -webkit-text-size-adjust: 100%;
  }
  $pagedCss
  p, li, div, span, blockquote, dd, dt, td, th, section, article {
    color: ${widget.textColorCss} !important;
    max-width: 100% !important;
  }
  h1, h2, h3, h4, h5, h6 {
    color: ${widget.textColorCss} !important;
    max-width: 100% !important;
    overflow-wrap: break-word !important;
  }
  a, a * {
    color: ${widget.accentColorCss} !important;
  }
  a[epub\\:type~="noteref"], a[role="doc-noteref"], sup a, a.footnote, a.noteref {
    display: inline-block;
    padding: 0 3px;
    border-radius: 4px;
    font-weight: 700 !important;
    text-decoration: none !important;
    background: rgba(128, 90, 40, 0.14);
  }
  p, li, blockquote { text-align: ${widget.textAlignCss} !important; }
  p { text-indent: 1.5em; margin-top: 0; margin-bottom: 0.65em; }
  h1 + p, h2 + p, h3 + p, h4 + p, h5 + p, h6 + p, p.drop, p.no-indent { text-indent: 0 !important; }
  .bibliography p, p.bibliography, p.bib-entry { padding-left: 2em !important; text-indent: -2em !important; text-align: left !important; }
  img, svg, video, canvas, figure { max-width: 100% !important; height: auto !important; }
  pre, code { white-space: pre-wrap !important; word-break: break-word !important; max-width: 100% !important; }
  table { display: block; overflow-x: auto; max-width: 100% !important; border-collapse: collapse; }
</style>
<script id="thien-thu-apple-books-bridge">
(function() {
  var isPaged = ${widget.isPaged ? 'true' : 'false'};
  var hPad = $hPad;
  var footnoteMap = $footnotesJson;

  function cleanNoteText(text) {
    return (text || '').replace(/[↩↑↵]/g, ' ').replace(/\\s+/g, ' ').trim();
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
        var clone = target.cloneNode(true);
        var backlinks = clone.querySelectorAll('a[role="doc-backlink"], a[epub\\\\:type~="backlink"], a.backlink');
        for (var i = 0; i < backlinks.length; i++) backlinks[i].remove();
        var txt = cleanNoteText(clone.innerText || clone.textContent);
        if (txt) return txt;
      }
    }
    var titleAttr = anchorEl.getAttribute('title') || anchorEl.getAttribute('data-footnote');
    if (looksLikeNoteMarker && titleAttr) return cleanNoteText(titleAttr);
    return null;
  }

  // Phân trang CSS Multi-Column kiểu Apple Books / Readium
  function setupAppleBooksPagination() {
    if (!isPaged || !document.body) return;
    if (document.getElementById('thien-thu-pager')) return;

    var pager = document.createElement('div');
    pager.id = 'thien-thu-pager';
    var cols = document.createElement('div');
    cols.id = 'thien-thu-columns';

    while (document.body.firstChild) {
      cols.appendChild(document.body.firstChild);
    }
    pager.appendChild(cols);
    document.body.appendChild(pager);

    var vw = window.innerWidth || 390;
    var colW = Math.max(120, vw - hPad * 2);
    cols.style.columnWidth = colW + 'px';
    cols.style.webkitColumnWidth = colW + 'px';

    function reportPage() {
      var width = Math.max(1, vw);
      var total = Math.max(1, Math.round(cols.scrollWidth / width));
      var page = Math.max(0, Math.min(total - 1, Math.round(pager.scrollLeft / width)));
      if (window.ThienThuPageInfo) {
        window.ThienThuPageInfo.postMessage(JSON.stringify({ page: page, total: total }));
      }
    }

    var snapTimer = null;
    pager.addEventListener('scroll', function() {
      clearTimeout(snapTimer);
      snapTimer = setTimeout(reportPage, 90);
    }, { passive: true });

    window.__thienThuGoToPage = function(index) {
      var target = Math.max(0, index) * vw;
      pager.scrollTo({ left: target, behavior: 'smooth' });
    };
    window.__thienThuFlip = function(delta) {
      var cur = Math.round(pager.scrollLeft / vw);
      pager.scrollTo({ left: Math.max(0, cur + delta) * vw, behavior: 'smooth' });
    };

    setTimeout(reportPage, 120);
    setTimeout(reportPage, 500);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', setupAppleBooksPagination);
  } else {
    setupAppleBooksPagination();
  }

  document.addEventListener('click', function(e) {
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

    if (window.ThienThuChrome) {
      window.ThienThuChrome.postMessage('toggle');
    }
  }, true);

  // Nhấn đúp vào đoạn văn để yêu cầu Lazibook đọc ngay từ đoạn đó
  document.addEventListener('dblclick', function(e) {
    var block = e.target && e.target.closest ? e.target.closest('p, li, blockquote, h1, h2, h3') : null;
    if (block && window.ThienThuSpeak) {
      var txt = (block.innerText || block.textContent || '').replace(/\\s+/g, ' ').trim();
      if (txt) window.ThienThuSpeak.postMessage(txt);
    }
  });
})();
</script>''';
    if (raw.contains('</head>')) {
      return raw.replaceFirst('</head>', '$injectedHead</head>');
    }
    return '<!DOCTYPE html><html><head><meta charset="utf-8"/>'
        '<meta name="viewport" content="width=device-width, initial-scale=1.0"/>'
        '$injectedHead</head><body>$raw</body></html>';
  }

  @override
  Widget build(BuildContext context) {
    if (_supported && _controller != null) {
      return WebViewWidget(controller: _controller!);
    }

    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.web_outlined, size: 36, color: palette.accent),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Chế độ EPUB gốc (Apple Books Pagination)',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Trên Android & iOS thật, chế độ “Gốc” chạy bộ phân trang cột CSS3 kiểu Apple Books giữ nguyên CSS, font, bảng biểu, SVG và hình ảnh gốc của tệp EPUB. '
                  'Bạn có thể chuyển sang tab “Êm” để đọc dạng cuộn giấy 3D ngay tại đây.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
