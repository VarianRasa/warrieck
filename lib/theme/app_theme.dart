import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../constants/constants.dart';

/// Workout-specific semantic colors that sit alongside Material 3's
/// [ColorScheme]. The 2026 paper redesign mutes the old rainbow per-format
/// palette: each format keeps a desaturated identity hue used only for small
/// markers (ticks, icons, chips), never for large fills.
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
    amrap: Color(0xFF9A5B28),
    forTime: Color(0xFF4E7A86),
    tabata: Color(0xFF4E8F5F),
    emom: Color(0xFF676FA8),
    work: Color(0xFF2E7D46),
    rest: Color(0xFFA15A3C),
  );

  static const dark = WorkoutColors(
    amrap: Color(0xFFD9A05F),
    forTime: Color(0xFF93C4D1),
    tabata: Color(0xFF9BD3A8),
    emom: Color(0xFFB3BCE8),
    work: Color(0xFF9BD3A8),
    rest: Color(0xFFE0AC8E),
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

/// Paper-and-ink theme translated from the reference comp: grey ground,
/// hairline-framed sheet, one mint accent, ink primary actions, flat cards.
class AppThemeData {
  AppThemeData._();

  /// Ink of the reference panel border and primary actions.
  static const Color seedColor = Color(0xFF1B1B18);

  static ThemeData light() => _buildTheme(
    brightness: Brightness.light,
    scheme: _lightScheme,
    workoutColors: WorkoutColors.light,
    ground: const Color(0xFFE7E7E0),
  );

  static ThemeData dark() => _buildTheme(
    brightness: Brightness.dark,
    scheme: _darkScheme,
    workoutColors: WorkoutColors.dark,
    ground: const Color(0xFF111110),
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1B1B18),
    onPrimary: Color(0xFFF5F5F0),
    primaryContainer: Color(0xFFDCE9DC),
    onPrimaryContainer: Color(0xFF1E2B1C),
    secondary: Color(0xFF3E7A4E),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE3EDE2),
    onSecondaryContainer: Color(0xFF24402B),
    tertiary: Color(0xFF6B6B62),
    onTertiary: Color(0xFFF5F5F0),
    tertiaryContainer: Color(0xFFE9E6DC),
    onTertiaryContainer: Color(0xFF2B2B25),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFF5F5F0),
    onSurface: Color(0xFF1B1B18),
    onSurfaceVariant: Color(0xFF5C5C54),
    surfaceContainerLowest: Color(0xFFFBFBF7),
    surfaceContainerLow: Color(0xFFEFEFE8),
    surfaceContainer: Color(0xFFE7E7DF),
    surfaceContainerHigh: Color(0xFFDFDFD6),
    surfaceContainerHighest: Color(0xFFD6D6CB),
    outline: Color(0xFF9A9A90),
    outlineVariant: Color(0xFFC6C6BA),
    inverseSurface: Color(0xFF1B1B18),
    onInverseSurface: Color(0xFFF0F0EA),
    inversePrimary: Color(0xFFE7E7DF),
    surfaceTint: Color(0xFFF5F5F0),
    scrim: Color(0xFF000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFECECE3),
    onPrimary: Color(0xFF1B1B18),
    primaryContainer: Color(0xFF2C4634),
    onPrimaryContainer: Color(0xFFCFE8D2),
    secondary: Color(0xFF9BD3A8),
    onSecondary: Color(0xFF14301B),
    secondaryContainer: Color(0xFF2C3A2E),
    onSecondaryContainer: Color(0xFFCFE8D2),
    tertiary: Color(0xFFB9B9AC),
    onTertiary: Color(0xFF23231D),
    tertiaryContainer: Color(0xFF33332B),
    onTertiaryContainer: Color(0xFFE7E7DF),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF1D1D1A),
    onSurface: Color(0xFFECECE3),
    onSurfaceVariant: Color(0xFFB9B9AC),
    surfaceContainerLowest: Color(0xFF25251F),
    surfaceContainerLow: Color(0xFF23231D),
    surfaceContainer: Color(0xFF2A2A24),
    surfaceContainerHigh: Color(0xFF33332B),
    surfaceContainerHighest: Color(0xFF3D3D34),
    outline: Color(0xFF8B8B7F),
    outlineVariant: Color(0xFF45443A),
    inverseSurface: Color(0xFFECECE3),
    onInverseSurface: Color(0xFF1D1D1A),
    inversePrimary: Color(0xFF2C4634),
    surfaceTint: Color(0xFF1D1D1A),
    scrim: Color(0xFF000000),
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required WorkoutColors workoutColors,
    required Color ground,
  }) {
    final typography = Typography.material2021(platform: defaultTargetPlatform);
    final baseTextTheme = brightness == Brightness.dark
        ? typography.white
        : typography.black;
    final tabular = <FontFeature>[const FontFeature.tabularFigures()];
    final textTheme = baseTextTheme
        .apply(
          fontFamily: 'NotoSans',
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        )
        .copyWith(
          displayLarge: baseTextTheme.displayLarge?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -2,
            fontFeatures: tabular,
          ),
          displayMedium: baseTextTheme.displayMedium?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -1.5,
            fontFeatures: tabular,
          ),
          headlineLarge: baseTextTheme.headlineLarge?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.8,
            fontFeatures: tabular,
          ),
          headlineMedium: baseTextTheme.headlineMedium?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            fontFeatures: tabular,
          ),
          headlineSmall: baseTextTheme.headlineSmall?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontFamily: 'NotoSans',
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      side: BorderSide(color: scheme.outlineVariant),
    );
    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      borderSide: BorderSide(color: scheme.onSurface, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      fontFamily: 'NotoSans',
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[workoutColors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
        actionsIconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: AppTheme.elevationLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          side: BorderSide(color: scheme.outline),
        ),
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacing16,
          vertical: AppTheme.spacing12,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: focusedFieldBorder,
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: focusedFieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        floatingLabelStyle: TextStyle(color: scheme.onSurface),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        helperStyle: TextStyle(color: scheme.onSurfaceVariant),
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
          shape: pillShape,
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
          shape: pillShape,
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
          side: BorderSide(color: scheme.outline),
          elevation: 0,
          shape: pillShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing16,
            vertical: AppTheme.spacing8,
          ),
          foregroundColor: scheme.onSurface,
          shape: pillShape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: scheme.onSurfaceVariant,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        shape: const CircleBorder(),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        selectedColor: scheme.primary,
        disabledColor: scheme.surfaceContainerLow,
        side: BorderSide(color: scheme.outlineVariant),
        shape: pillShape,
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        secondaryLabelStyle: TextStyle(color: scheme.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        subtitleTextStyle: TextStyle(color: scheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        minVerticalPadding: AppTheme.spacing8,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.surfaceContainerLowest;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(scheme.outline),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall / 2),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.onSurface,
        circularTrackColor: scheme.surfaceContainerHighest,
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
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          foregroundColor: scheme.onSurfaceVariant,
          backgroundColor: scheme.surfaceContainerLow,
          side: BorderSide(color: scheme.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surfaceContainerLow,
          border: fieldBorder,
          enabledBorder: fieldBorder,
          focusedBorder: focusedFieldBorder,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing16,
            vertical: AppTheme.spacing12,
          ),
        ),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
            scheme.surfaceContainerLowest,
          ),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: WidgetStatePropertyAll(AppTheme.elevationLarge),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              side: BorderSide(color: scheme.outlineVariant),
            ),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: AppTheme.elevationLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          side: BorderSide(color: scheme.outlineVariant),
        ),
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
