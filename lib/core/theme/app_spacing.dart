import 'package:flutter/material.dart';

/// Quy chuẩn khoảng cách thoáng và bo góc mềm mại.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  static const double screenPadding = 20;
  static const double cardPadding = 16;

  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 22;
  static const double radiusPill = 999;

  static const BorderRadius cardRadius = BorderRadius.all(
    Radius.circular(radiusMd),
  );
  static const BorderRadius coverRadius = BorderRadius.all(
    Radius.circular(radiusSm + 2),
  );
  static const BorderRadius pillRadius = BorderRadius.all(
    Radius.circular(radiusPill),
  );
}
