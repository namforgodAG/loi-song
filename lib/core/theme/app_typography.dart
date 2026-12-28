import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Hệ thống kiểu chữ tối ưu cho tiếng Việt:
/// - Giao diện (UI): Inter (sans-serif, hiện đại, rõ dấu).
/// - Nội dung sách: Lora / Merriweather (serif, êm mắt khi đọc lâu).
///
/// Ở Giai đoạn 2, chúng ta sẽ nhúng file font .ttf offline vào assets/fonts/
/// để đảm bảo hiển thị giống hệt nhau trên cả Android và iOS khi không có mạng.
abstract final class AppTypography {
  static const String uiFontFamily = 'Inter';
  static const String readingFontFamily = 'Lora';

  static TextTheme buildUiTextTheme(AppPalette palette) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.25,
        color: palette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: palette.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: palette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      labelSmall: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: palette.textSecondary,
      ),
    );
  }

  /// Kiểu chữ chuẩn dùng riêng cho trang đọc sách và đoạn trích.
  static TextStyle readingBody({
    required AppPalette palette,
    double fontSize = 18,
    double lineHeight = 1.75,
  }) {
    return TextStyle(
      fontFamily: readingFontFamily,
      fontSize: fontSize,
      height: lineHeight,
      color: palette.textPrimary,
      letterSpacing: 0.1,
    );
  }
}
