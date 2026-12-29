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

  /// Chủ đề Sáng: Trắng ngà dịu mắt, chữ mực đen sâu sắc nét (tương phản cao).
  static const AppPalette light = AppPalette(
    background: Color(0xFFFAF9F5),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF0EDE5),
    textPrimary: Color(0xFF111110),
    textSecondary: Color(0xFF3E3B34),
    border: Color(0xFFD6D0C4),
    accent: Color(0xFF1D3B4F),
    accentSoft: Color(0xFFE3EEF5),
    accentOnColor: Color(0xFFFFFFFF),
    gold: Color(0xFF9E7127),
    navBackground: Color(0xFFFFFFFF),
  );

  /// Chủ đề Sepia: Vàng kem ấm áp, chữ nâu đen đậm rõ nét không bị nhạt nhoà.
  static const AppPalette sepia = AppPalette(
    background: Color(0xFFF5EDD8),
    surface: Color(0xFFFCF7EA),
    surfaceElevated: Color(0xFFEBE0C5),
    textPrimary: Color(0xFF1C130A),
    textSecondary: Color(0xFF4A3825),
    border: Color(0xFFCBBBA0),
    accent: Color(0xFF633912),
    accentSoft: Color(0xFFE7D7B9),
    accentOnColor: Color(0xFFFFFFFF),
    gold: Color(0xFF8F5E1E),
    navBackground: Color(0xFFFCF7EA),
  );

  /// Chủ đề Tối: Nền than sâu, chữ trắng kem sáng rõ và nhãn phụ tương phản cao.
  static const AppPalette dark = AppPalette(
    background: Color(0xFF121211),
    surface: Color(0xFF1C1B19),
    surfaceElevated: Color(0xFF262522),
    textPrimary: Color(0xFFF7F4EE),
    textSecondary: Color(0xFFC9C3B8),
    border: Color(0xFF3D3A34),
    accent: Color(0xFF93BDDD),
    accentSoft: Color(0xFF21303B),
    accentOnColor: Color(0xFF0E1317),
    gold: Color(0xFFE2B872),
    navBackground: Color(0xFF181715),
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
