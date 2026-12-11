import 'package:flutter/material.dart';

class AppTheme {
  // Durasi animasi — motion is crisp: state changes land in 100ms.
  static const Duration shortAnimation = Duration(milliseconds: 100);
  static const Duration mediumAnimation = Duration(milliseconds: 150);
  static const Duration longAnimation = Duration(milliseconds: 200);

  // Route transitions (DESIGN.md motion tokens): branch switches use the
  // 200ms surface-enter curve; pushed detail routes enter on the same curve
  // and exit faster (150ms) so the back action feels immediate.
  static const Duration pageEnterDuration = Duration(milliseconds: 200);
  static const Duration pageExitDuration = Duration(milliseconds: 150);

  // Spacing — strict 8px grid with a 4px micro-step.
  static const double spacing4 = 4.0;
  static const double spacing8 = 8.0;
  static const double spacing12 = 12.0;
  static const double spacing16 = 16.0;
  static const double spacing20 = 20.0;
  static const double spacing24 = 24.0;
  static const double spacing32 = 32.0;
  static const double spacing40 = 40.0;
  static const double spacing48 = 48.0;

  // Border radius — Neo-Brutal sharp geometry: 0px is the default for
  // cards, inputs, and timer wells; 2px for buttons; 4px for hero frames.
  // The 9999px token is reserved strictly for circular switch thumbs.
  static const double radiusSmall = 0.0;
  static const double radiusMedium = 2.0;
  static const double radiusLarge = 4.0;
  static const double radiusXLarge = 4.0;

  // Elevation — flat color blocking with bold 2px borders replaces soft
  // shadows; only dialogs and menus lift.
  static const double elevationSmall = 0.0;
  static const double elevationMedium = 0.0;
  static const double elevationLarge = 8.0;

  // Structural borders. Cards/panels use a bold 2px frame; inner divisions
  // (row separators, header underlines) use a 1px line in the same slate.
  static const double borderWidth = 2.0;
  static const double hairlineWidth = 1.0;

  // Legacy panel tokens kept for source compatibility during the redesign.
  // The Neo-Brutal world has no inset sheet: panels sit flush on the ground.
  static const double panelOuterMargin = 0.0;
  static const double panelBorderWidth = borderWidth;

  // Layout and responsive breakpoints
  static const double breakpointMedium = 600.0;
  static const double breakpointExpanded = 1200.0;

  // Navigation rail (Figma persistent left rail). Below [railCollapsedBreakpoint]
  // the rail collapses to icon-only; below [breakpointMedium] compact screens
  // use a bottom navigation bar instead.
  static const double railBreakpoint = 1024.0;
  static const double railCollapsedBreakpoint = 720.0;
  static const double railWidth = 240.0;
  static const double railCollapsedWidth = 76.0;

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
