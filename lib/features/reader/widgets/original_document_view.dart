import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// Hiển thị **toàn bộ thiết kế nguyên bản** (HTML, CSS, bảng biểu, font chữ,
/// SVG, ảnh nhúng, màu nền, drop-cap...) của tệp sách gốc ngay trong app
/// bằng WebView gốc trên Android & iOS.
class OriginalDocumentView extends StatefulWidget {
  const OriginalDocumentView({
    super.key,
    required this.html,
    required this.topPadding,
    required this.bottomPadding,
    this.textAlignCss = 'justify',
    this.onTapToggleChrome,
  });

  final String html;
  final double topPadding;
  final double bottomPadding;
  final String textAlignCss;
  final VoidCallback? onTapToggleChrome;

  /// True khi chạy trên Android/iOS có WebView gốc hoạt động.
  static bool get isSupported {
    if (kIsWeb) return false;
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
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
            oldWidget.textAlignCss != widget.textAlignCss) &&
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
        ..loadHtmlString(_withSafePadding(widget.html));
      _controller = controller;
      _supported = true;
    } catch (_) {
      _supported = false;
    }
  }

  String _withSafePadding(String raw) {
    final paddingCss = '''
<style id="loi-song-viewport-safe">
  html { -webkit-text-size-adjust: 100%; }
  body {
    padding-top: ${widget.topPadding.round()}px !important;
    padding-bottom: ${widget.bottomPadding.round()}px !important;
    overflow-wrap: break-word;
    word-wrap: break-word;
  }
  p, li, blockquote { text-align: ${widget.textAlignCss} !important; }
  p { text-indent: 1.5em; margin-top: 0; margin-bottom: 0.65em; }
  h1 + p, h2 + p, h3 + p, h4 + p, h5 + p, h6 + p, p.drop, p.no-indent { text-indent: 0 !important; }
  .bibliography p, p.bibliography, p.bib-entry { padding-left: 2em !important; text-indent: -2em !important; text-align: left !important; }
  img, svg, video, canvas { max-width: 100% !important; height: auto !important; }
  table { max-width: 100% !important; }
</style>''';
    if (raw.contains('</head>')) {
      return raw.replaceFirst('</head>', '$paddingCss</head>');
    }
    return '<!DOCTYPE html><html><head><meta charset="utf-8"/>'
        '<meta name="viewport" content="width=device-width, initial-scale=1.0"/>'
        '$paddingCss</head><body>$raw</body></html>';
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
                  'Chế độ xem nguyên bản (WebView)',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Trên Android & iOS thật, chế độ “Gốc” sẽ mở toàn bộ CSS, font, bảng biểu, SVG và hình ảnh gốc của tệp bằng WebView. '
                  'Bạn có thể chuyển sang tab “Êm” để đọc dạng Apple Books ngay tại đây.',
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
