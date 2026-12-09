import 'package:flutter/material.dart';

class AppTheme {
  // Durasi animasi
  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 300);
  static const Duration longAnimation = Duration(milliseconds: 500);

  // Spacing
  static const double spacing4 = 4.0;
  static const double spacing8 = 8.0;
  static const double spacing12 = 12.0;
  static const double spacing16 = 16.0;
  static const double spacing20 = 20.0;
  static const double spacing24 = 24.0;
  static const double spacing32 = 32.0;
  static const double spacing40 = 40.0;
  static const double spacing48 = 48.0;

  // Border radius — the reference panel language is near-square: hairline
  // frames with a small radius, pills only for circular actions.
  static const double radiusSmall = 4.0;
  static const double radiusMedium = 8.0;
  static const double radiusLarge = 10.0;
  static const double radiusXLarge = 12.0;

  // Elevation — paper sheets stay flat; only dialogs lift.
  static const double elevationSmall = 0.0;
  static const double elevationMedium = 1.0;
  static const double elevationLarge = 8.0;

  // Panel frame (reference comp): outer sheet inset from the page ground.
  static const double panelOuterMargin = 10.0;
  static const double panelBorderWidth = 1.0;
  static const double hairlineWidth = 1.0;

  // Layout and responsive breakpoints
  static const double breakpointMedium = 600.0;
  static const double breakpointExpanded = 1200.0;
  static const double pageMaxWidth = 1200.0;
  static const double formMaxWidth = 800.0;
  static const double timerMaxWidth = 960.0;
  static const double pagePaddingCompact = 16.0;
  static const double pagePaddingMedium = 24.0;
  static const double pagePaddingExpanded = 32.0;
  static const double controlGap = 12.0;
  static const double sectionGap = 24.0;

  // Animation curves
  static const Curve defaultCurve = Curves.easeInOut;
  static const Curve bounceCurve = Curves.bounceOut;
  static const Curve elasticCurve = Curves.elasticOut;
}
