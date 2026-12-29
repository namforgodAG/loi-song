import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Chuẩn hoá nội dung chú thích:
/// - Bỏ nhãn đầu kiểu `"Chú thích"`, `"Chú thích 1:"`, `"Chú thích [1]"`, `"Footnote 1:"`.
/// - Giữ nguyên thẻ định dạng **in đậm** (`<b>`, `<strong>`) và *in nghiêng* (`<i>`, `<em>`).
/// - Không lộ bất kỳ thẻ HTML thô nào ra màn hình.
abstract final class FootnoteContentFormatter {
  static final RegExp _leadingLabelRe = RegExp(
    r'^(?:\s*</?(?:b|strong|i|em)>)*\s*'
    r'(?:chú\s*thích|chu\s*thich|chú\s*giải|footnote|endnote|note)'
    r'(?:\s*(?:\[[^\]]{1,6}\]|\([^\)]{1,6}\)|\*+|†|‡|§|\d+[a-z]?))?'
    r'\s*[:.\-–—]?\s*'
    r'(?:</(?:b|strong|i|em)>\s*)*'
    r'(?:[:.\-–—]\s*)?',
    caseSensitive: false,
  );

  /// Bỏ nhãn `"Chú thích [số]:"` ở đầu nội dung mà vẫn giữ các thẻ `<b>`/`<i>` phía sau.
  static String stripLeadingLabel(String raw) {
    var text = raw.replaceAll(RegExp(r'[↩↑↵]'), ' ').trim();
    // Chỉ xoá tiền tố "Chú thích" khi thật sự là nhãn (có dấu ":", ".", "-", số/[1], hoặc thẻ b/i bao riêng nhãn),
    // tránh cắt nhầm một câu tiếng Việt tự nhiên bắt đầu bằng từ "Chú thích".
    final isLabel = RegExp(
      r'^(?:\s*<(?:b|strong|i|em)>\s*)*(?:chú\s*thích|chu\s*thich|chú\s*giải|footnote|endnote|note)'
      r'(?:\s*(?:\[[^\]]{1,6}\]|\([^\)]{1,6}\)|\*+|†|‡|§|\d+[a-z]?))?'
      r'(?:\s*[:.\-–—]|\s*</(?:b|strong|i|em)>\s*|\s*$)',
      caseSensitive: false,
    ).hasMatch(text);
    if (isLabel) {
      final stripped = text.replaceFirst(_leadingLabelRe, '').trim();
      if (stripped.isNotEmpty) {
        text = stripped;
      }
    }
    // Bỏ thẻ mở/đóng mồ côi nếu việc cắt nhãn để lại thẻ đóng ngay đầu chuỗi.
    text = text.replaceFirst(RegExp(r'^(?:\s*</(?:b|strong|i|em)>)+\s*'), '');
    return text.trim();
  }

  /// Trả về chuỗi đã giải mã thẻ HTML cơ bản (`<b>/<strong>/<i>/<em>`) sang dạng thuần.
  static String toPlainText(String raw) {
    return stripLeadingLabel(raw)
        .replaceAll(RegExp(r'</?(?:b|strong|i|em)>', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool hasInlineFormatting(String cleaned) =>
      RegExp(r'</?(?:b|strong|i|em)>', caseSensitive: false).hasMatch(cleaned);

  /// Chuyển chuỗi có thẻ `<b>`/`<strong>`/`<i>`/`<em>` thành danh sách `TextSpan` giữ nguyên đậm/nghiêng.
  static List<TextSpan> buildFormattedSpans(String cleaned) {
    final tokenRe = RegExp(
      r'<(/)?(b|strong|i|em)>',
      caseSensitive: false,
    );
    final spans = <TextSpan>[];
    var boldDepth = 0;
    var italicDepth = 0;
    var cursor = 0;

    void push(String segment) {
      if (segment.isEmpty) return;
      spans.add(
        TextSpan(
          text: segment,
          style: TextStyle(
            fontWeight: boldDepth > 0 ? FontWeight.w700 : null,
            fontStyle: italicDepth > 0 ? FontStyle.italic : null,
          ),
        ),
      );
    }

    for (final m in tokenRe.allMatches(cleaned)) {
      if (m.start > cursor) {
        push(cleaned.substring(cursor, m.start));
      }
      final isClose = m.group(1) == '/';
      final tag = m.group(2)!.toLowerCase();
      if (tag == 'b' || tag == 'strong') {
        boldDepth = isClose ? (boldDepth - 1).clamp(0, 99) : boldDepth + 1;
      } else {
        italicDepth = isClose ? (italicDepth - 1).clamp(0, 99) : italicDepth + 1;
      }
      cursor = m.end;
    }
    if (cursor < cleaned.length) {
      push(cleaned.substring(cursor));
    }
    return spans;
  }
}

/// Popup chú thích có **nền mờ kính (frosted blur)** dịu mắt:
/// - **Không hiển thị** nhãn `"Chú thích"` — chỉ hiện thẳng nội dung chú thích.
/// - Giữ nguyên **in đậm** và *in nghiêng* bên trong.
/// - **Căn đều hai biên** (`TextAlign.justify`) gọn gàng như sách in.
/// Chạm bất kỳ đâu để đóng.
Future<void> showTransparentFootnote(
  BuildContext context, {
  required String content,
  String fontFamily = 'Lora',
  double fontSize = 15,
}) {
  final palette = context.palette;
  final cleaned = FootnoteContentFormatter.stripLeadingLabel(content);
  final baseStyle = TextStyle(
    fontFamily: fontFamily,
    fontSize: fontSize,
    height: 1.62,
    color: palette.textPrimary,
    fontWeight: FontWeight.w400,
  );
  final hasRich = FootnoteContentFormatter.hasInlineFormatting(cleaned);

  return showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    barrierDismissible: true,
    builder: (ctx) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(ctx).pop(),
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.55),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: hasRich
                          ? Text.rich(
                              TextSpan(
                                style: baseStyle,
                                children: FootnoteContentFormatter
                                    .buildFormattedSpans(cleaned),
                              ),
                              textAlign: TextAlign.justify,
                            )
                          : Text(
                              cleaned,
                              textAlign: TextAlign.justify,
                              style: baseStyle,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
