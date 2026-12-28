import 'package:flutter/material.dart';

/// 3 chế độ hiển thị lấy cảm hứng từ Apple Books & Lazibook.
enum ReadingThemeMode {
  light('Sáng', 'Nền trắng ngà dịu mắt cho ban ngày'),
  sepia('Sepia', 'Nền vàng kem ấm áp giống trang sách giấy'),
  dark('Tối', 'Nền xám than êm dịu cho buổi tối');

  const ReadingThemeMode(this.label, this.description);
  final String label;
  final String description;
}

/// Bảng màu ngữ nghĩa dùng chung cho toàn bộ ứng dụng.
/// Dùng ThemeExtension để chuyển đổi Sáng / Sepia / Tối mượt mà.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.accent,
    required this.accentSoft,
    required this.accentOnColor,
    required this.gold,
    required this.navBackground,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color accent;
  final Color accentSoft;
  final Color accentOnColor;
  final Color gold;
  final Color navBackground;

  /// Chủ đề Sáng: Trắng ngà ấm, giảm chói gắt.
  static const AppPalette light = AppPalette(
    background: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF3F1EC),
    textPrimary: Color(0xFF1C1B18),
    textSecondary: Color(0xFF6E6A61),
    border: Color(0xFFE8E4DC),
    accent: Color(0xFF2D4A5E),
    accentSoft: Color(0xFFE9F0F4),
    accentOnColor: Color(0xFFFFFFFF),
    gold: Color(0xFFB48A4A),
    navBackground: Color(0xFFFFFFFF),
  );

  /// Chủ đề Sepia: Vàng kem cổ điển, lý tưởng để đọc dài.
  static const AppPalette sepia = AppPalette(
    background: Color(0xFFF4ECD8),
    surface: Color(0xFFFBF6E9),
    surfaceElevated: Color(0xFFEFE4CC),
    textPrimary: Color(0xFF3B3124),
    textSecondary: Color(0xFF786952),
    border: Color(0xFFDFD3B8),
    accent: Color(0xFF7D4E24),
    accentSoft: Color(0xFFEDE0C7),
    accentOnColor: Color(0xFFFFFFFF),
    gold: Color(0xFFA87638),
    navBackground: Color(0xFFFBF6E9),
  );

  /// Chủ đề Tối: Xám than mềm mại, bảo vệ mắt ban đêm.
  static const AppPalette dark = AppPalette(
    background: Color(0xFF141413),
    surface: Color(0xFF1E1D1B),
    surfaceElevated: Color(0xFF262522),
    textPrimary: Color(0xFFEAE6DF),
    textSecondary: Color(0xFF9A948A),
    border: Color(0xFF2E2C28),
    accent: Color(0xFF7FA6BF),
    accentSoft: Color(0xFF222D35),
    accentOnColor: Color(0xFF141413),
    gold: Color(0xFFD4AA68),
    navBackground: Color(0xFF191816),
  );

  static AppPalette fromMode(ReadingThemeMode mode) => switch (mode) {
    ReadingThemeMode.light => light,
    ReadingThemeMode.sepia => sepia,
    ReadingThemeMode.dark => dark,
  };

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? accent,
    Color? accentSoft,
    Color? accentOnColor,
    Color? gold,
    Color? navBackground,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentOnColor: accentOnColor ?? this.accentOnColor,
      gold: gold ?? this.gold,
      navBackground: navBackground ?? this.navBackground,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentOnColor: Color.lerp(accentOnColor, other.accentOnColor, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
