import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/constants.dart';

/// Workout-specific semantic colors that sit alongside Material 3's
/// [ColorScheme]. The Neo-Brutal world (docs/warrieck_design_system.md)
/// alternates the emblem's electric cyan and cobalt violet across formats,
/// matching the Figma frames: AMRAP and TABATA read cyan, FOR TIME and EMOM
/// read violet; work intervals are cyan, rests are violet.
@immutable
class WorkoutColors extends ThemeExtension<WorkoutColors> {
  final Color amrap;
  final Color forTime;
  final Color tabata;
  final Color emom;
  final Color work;
  final Color rest;

  const WorkoutColors({
    required this.amrap,
    required this.forTime,
    required this.tabata,
    required this.emom,
    required this.work,
    required this.rest,
  });

  static const light = WorkoutColors(
    amrap: Color(0xFF00719E),
    forTime: Color(0xFF5B3DF0),
    tabata: Color(0xFF00719E),
    emom: Color(0xFF5B3DF0),
    work: Color(0xFF00719E),
    rest: Color(0xFF5B3DF0),
  );

  static const dark = WorkoutColors(
    amrap: Color(0xFF00C8FF),
    forTime: Color(0xFFA594FF),
    tabata: Color(0xFF00C8FF),
    emom: Color(0xFFA594FF),
    work: Color(0xFF00C8FF),
    rest: Color(0xFFA594FF),
  );

  Color colorFor(String type) {
    switch (type) {
      case 'amrap':
        return amrap;
      case 'forTime':
      case 'fortime':
      case 'for_time':
        return forTime;
      case 'tabata':
        return tabata;
      case 'emom':
        return emom;
      default:
        return amrap;
    }
  }

  @override
  WorkoutColors copyWith({
    Color? amrap,
    Color? forTime,
    Color? tabata,
    Color? emom,
    Color? work,
    Color? rest,
  }) {
    return WorkoutColors(
      amrap: amrap ?? this.amrap,
      forTime: forTime ?? this.forTime,
      tabata: tabata ?? this.tabata,
      emom: emom ?? this.emom,
      work: work ?? this.work,
      rest: rest ?? this.rest,
    );
  }

  @override
  WorkoutColors lerp(covariant ThemeExtension<WorkoutColors>? other, double t) {
    if (other is! WorkoutColors) return this;
    return WorkoutColors(
      amrap: Color.lerp(amrap, other.amrap, t)!,
      forTime: Color.lerp(forTime, other.forTime, t)!,
      tabata: Color.lerp(tabata, other.tabata, t)!,
      emom: Color.lerp(emom, other.emom, t)!,
      work: Color.lerp(work, other.work, t)!,
      rest: Color.lerp(rest, other.rest, t)!,
    );
  }
}

/// Warrieck Neo-Brutal theme (docs/warrieck_design_system.md): midnight
/// obsidian surfaces, bold 2px slate borders, zero-radius geometry, electric
/// cyan primaries and cobalt-violet secondaries. Dark is the source of truth
/// from the design-system document; light is its same-palette counterpart.
class AppThemeData {
  AppThemeData._();

  /// Electric cyan — the emblem's primary action color in both schemes.
  static const Color seedColor = Color(0xFF00C8FF);

  static ThemeData light() => _buildTheme(
    brightness: Brightness.light,
    scheme: _lightScheme,
    workoutColors: WorkoutColors.light,
    ground: const Color(0xFFE9ECF4),
  );

  static ThemeData dark() => _buildTheme(
    brightness: Brightness.dark,
    scheme: _darkScheme,
    workoutColors: WorkoutColors.dark,
    ground: const Color(0xFF10131C),
  );

  /// Light counterpart of the Neo-Brutal palette: powder ground, white
  /// recessed wells, slate-blue borders, deep cyan/violet accents that keep
  /// AA contrast on light surfaces.
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    // Deepened cyan: the dark scheme's #00C8FF reaches only ~1.7:1 as a
    // foreground on light surfaces, which fails WCAG AA wherever primary is
    // used as text/icon color (buttons, tabs, tags). #00719E — the same
    // deepened value WorkoutColors.light uses — reaches ~4.6-5.5:1 while
    // white onPrimary keeps filled-button contrast.
    primary: Color(0xFF00719E),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFBEE9FF),
    onPrimaryContainer: Color(0xFF003546),
    secondary: Color(0xFF5B3DF0),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE6DEFF),
    onSecondaryContainer: Color(0xFF2A1570),
    tertiary: Color(0xFF486581),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFD6E4F2),
    onTertiaryContainer: Color(0xFF243049),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFF2F4FA),
    onSurface: Color(0xFF14161F),
    onSurfaceVariant: Color(0xFF454B63),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F8FC),
    surfaceContainer: Color(0xFFEEF0F7),
    surfaceContainerHigh: Color(0xFFE4E8F3),
    surfaceContainerHighest: Color(0xFFD6DBEA),
    outline: Color(0xFF6E7690),
    outlineVariant: Color(0xFFA8B0C6),
    inverseSurface: Color(0xFF14161F),
    onInverseSurface: Color(0xFFE0E2EF),
    inversePrimary: Color(0xFF00C8FF),
    surfaceTint: Color(0xFFF2F4FA),
    scrim: Color(0xFF000000),
  );

  /// Dark scheme verbatim from docs/warrieck_design_system.md.
  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF00C8FF),
    onPrimary: Color(0xFF002B38),
    primaryContainer: Color(0xFF003546),
    onPrimaryContainer: Color(0xFFBEE9FF),
    secondary: Color(0xFFA594FF),
    onSecondary: Color(0xFF1D0061),
    secondaryContainer: Color(0xFF330098),
    onSecondaryContainer: Color(0xFFE6DEFF),
    tertiary: Color(0xFFBAC6E6),
    onTertiary: Color(0xFF243049),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF10131C),
    onSurface: Color(0xFFE0E2EF),
    onSurfaceVariant: Color(0xFFA9AAB7),
    surfaceContainerLowest: Color(0xFF0B0E17),
    surfaceContainerLow: Color(0xFF161924),
    surfaceContainer: Color(0xFF1B1F2B),
    surfaceContainerHigh: Color(0xFF252938),
    surfaceContainerHighest: Color(0xFF303546),
    outline: Color(0xFF86939A),
    outlineVariant: Color(0xFF4E566E),
    inverseSurface: Color(0xFFE0E2EF),
    onInverseSurface: Color(0xFF10131C),
    inversePrimary: Color(0xFF00719E),
    surfaceTint: Color(0xFF10131C),
    scrim: Color(0xFF000000),
  );

  /// Widget/unit tests have no network and no bundled fonts: calling the
  /// GoogleFonts factories there only produces asynchronous load errors
  /// (which poison unrelated tests) and inflates font metrics. In that
  /// environment the helpers below return plain family-named styles so the
  /// theme contract can be asserted without side effects.
  static bool? _cachedTestEnvironment;

  static bool get _inTestEnvironment => _cachedTestEnvironment ??=
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgets');

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required WorkoutColors workoutColors,
    required Color ground,
  }) {
    final tabular = <FontFeature>[const FontFeature.tabularFigures()];
    final onSurface = scheme.onSurface;
    final onVariant = scheme.onSurfaceVariant;

    TextStyle mono({
      double? fontSize,
      FontWeight? fontWeight,
      double? letterSpacing,
      double? height,
      Color? color,
    }) {
      if (_inTestEnvironment) {
        return TextStyle(
          fontFamily: 'SourceCodePro',
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          height: height,
          color: color,
          fontFeatures: tabular,
        );
      }
      return GoogleFonts.sourceCodePro(
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
        fontFeatures: tabular,
      );
    }

    TextStyle display({
      double? fontSize,
      FontWeight? fontWeight,
      double? letterSpacing,
      double? height,
      Color? color,
    }) {
      if (_inTestEnvironment) {
        return TextStyle(
          fontFamily: 'MonaSans',
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          height: height,
          color: color,
        );
      }
      return GoogleFonts.monaSans(
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );
    }

    TextStyle body({
      double? fontSize,
      FontWeight? fontWeight,
      double? letterSpacing,
      double? height,
      Color? color,
    }) {
      if (_inTestEnvironment) {
        return TextStyle(
          fontFamily: 'Commissioner',
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          height: height,
          color: color,
        );
      }
      return GoogleFonts.commissioner(
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );
    }

    final textTheme = TextTheme(
      displayLarge: mono(
        fontSize: 96,
        fontWeight: FontWeight.w700,
        letterSpacing: -2,
        height: 1.04,
        color: onSurface,
      ),
      displayMedium: mono(
        fontSize: 64,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.5,
        height: 1.05,
        color: onSurface,
      ),
      displaySmall: mono(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -1,
        color: onSurface,
      ),
      headlineLarge: display(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.15,
        color: onSurface,
      ),
      headlineMedium: display(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.21,
        color: onSurface,
      ),
      headlineSmall: display(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.27,
        color: onSurface,
      ),
      titleLarge: display(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: onSurface,
      ),
      titleMedium: display(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.38,
        color: onSurface,
      ),
      titleSmall: display(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.43,
        color: onSurface,
      ),
      bodyLarge: body(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: onSurface,
      ),
      bodyMedium: body(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.43,
        color: onSurface,
      ),
      bodySmall: body(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.33,
        color: onVariant,
      ),
      labelLarge: display(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.25,
        height: 1.29,
        color: onSurface,
      ),
      labelMedium: display(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.25,
        height: 1.33,
        color: onVariant,
      ),
      labelSmall: mono(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        height: 1.33,
        color: onVariant,
      ),
    );

    final structuralBorder = BorderSide(
      color: scheme.outlineVariant,
      width: AppTheme.borderWidth,
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      side: structuralBorder,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      borderSide: structuralBorder,
    );
    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      borderSide: BorderSide(
        color: scheme.primary,
        width: AppTheme.borderWidth,
      ),
    );
    final errorFieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      borderSide: BorderSide(color: scheme.error, width: AppTheme.borderWidth),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      fontFamily: _inTestEnvironment
          ? 'Commissioner'
          : GoogleFonts.commissioner().fontFamily,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[workoutColors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant,
            width: AppTheme.hairlineWidth,
          ),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
        actionsIconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: AppTheme.elevationLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          side: structuralBorder,
        ),
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: onVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: AppTheme.elevationLarge,
        modalBackgroundColor: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTheme.radiusLarge),
          ),
          side: structuralBorder,
        ),
        dragHandleColor: scheme.outline,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacing16,
          vertical: AppTheme.spacing12,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: focusedFieldBorder,
        errorBorder: errorFieldBorder,
        focusedErrorBorder: errorFieldBorder,
        labelStyle: TextStyle(color: onVariant),
        floatingLabelStyle: TextStyle(color: scheme.onSurface),
        hintStyle: TextStyle(color: onVariant),
        helperStyle: TextStyle(color: onVariant),
        errorStyle: TextStyle(color: scheme.error),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing20,
            vertical: AppTheme.spacing12,
          ),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing20,
            vertical: AppTheme.spacing12,
          ),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing20,
            vertical: AppTheme.spacing12,
          ),
          foregroundColor: scheme.onSurface,
          side: structuralBorder,
          elevation: 0,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing16,
            vertical: AppTheme.spacing8,
          ),
          foregroundColor: scheme.primary,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: scheme.onSurfaceVariant,
          hoverColor: scheme.surfaceContainerHigh,
          shape: buttonShape,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        shape: buttonShape,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primary,
        disabledColor: scheme.surfaceContainerLow,
        side: structuralBorder,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        subtitleTextStyle: TextStyle(color: onVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        minVerticalPadding: AppTheme.spacing8,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.onSurface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(scheme.outlineVariant),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        side: structuralBorder,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.onSurfaceVariant;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        circularTrackColor: scheme.surfaceContainerHighest,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: AppTheme.hairlineWidth,
        space: AppTheme.spacing16,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        actionTextColor: scheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          side: structuralBorder,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          foregroundColor: scheme.onSurfaceVariant,
          backgroundColor: scheme.surfaceContainerLowest,
          side: structuralBorder,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          ),
          textStyle: textTheme.labelMedium,
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surfaceContainerLowest,
          border: fieldBorder,
          enabledBorder: fieldBorder,
          focusedBorder: focusedFieldBorder,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing16,
            vertical: AppTheme.spacing12,
          ),
        ),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: WidgetStatePropertyAll(AppTheme.elevationLarge),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              side: structuralBorder,
            ),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: AppTheme.elevationLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          side: structuralBorder,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        iconTheme: WidgetStatePropertyAll(
          IconThemeData(color: scheme.onSurfaceVariant),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: scheme.outlineVariant,
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  static Color onColor(Color background) {
    final luminance = background.computeLuminance();
    final blackContrast = (luminance + 0.05) / 0.05;
    final whiteContrast = 1.05 / (luminance + 0.05);
    return blackContrast >= whiteContrast ? Colors.black : Colors.white;
  }
}

extension WorkoutColorsContext on BuildContext {
  WorkoutColors get workoutColors {
    return Theme.of(this).extension<WorkoutColors>() ?? WorkoutColors.light;
  }
}
