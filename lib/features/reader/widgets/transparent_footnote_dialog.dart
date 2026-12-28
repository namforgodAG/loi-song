import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Popup chú thích có **nền mờ kính (frosted blur)** dịu mắt — giữ được cảm giác
/// xuyên thấu trang sách phía sau nhưng đủ độ mờ và tương phản để đọc rõ nội dung.
/// Chạm bất kỳ đâu để đóng.
Future<void> showTransparentFootnote(
  BuildContext context, {
  required String content,
  String fontFamily = 'Lora',
  double fontSize = 15,
}) {
  final palette = context.palette;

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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      content,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontFamily: fontFamily,
                        fontSize: fontSize,
                        height: 1.65,
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w500,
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
