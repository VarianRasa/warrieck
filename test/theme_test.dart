import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:warrieck/theme/app_theme.dart';

void main() {
  test('light and dark themes expose the Material 3 contract', () {
    final lightTheme = AppThemeData.light();
    final darkTheme = AppThemeData.dark();

    expect(lightTheme.useMaterial3, isTrue);
    expect(darkTheme.useMaterial3, isTrue);
    expect(lightTheme.brightness, Brightness.light);
    expect(darkTheme.brightness, Brightness.dark);
    // Dark keeps the emblem cyan as primary. Light deepens it to #00719E
    // (the WorkoutColors.light cyan): #00C8FF as a foreground on light
    // surfaces reaches only ~1.7:1, below WCAG AA. See the contrast pairs
    // asserted in design_review_gaps_test.dart.
    expect(lightTheme.colorScheme.primary, const Color(0xFF00719E));
    expect(darkTheme.colorScheme.primary, const Color(0xFF00C8FF));
    expect(
      lightTheme.colorScheme.surfaceContainerLowest,
      isNot(darkTheme.colorScheme.surfaceContainerLowest),
    );
    expect(lightTheme.extension<WorkoutColors>(), isNotNull);
    expect(darkTheme.extension<WorkoutColors>(), isNotNull);
  });

  testWidgets('workout colors follow the active theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.light(),
        home: Builder(
          builder: (context) {
            final colors = context.workoutColors;
            expect(colors.amrap, WorkoutColors.light.amrap);
            expect(colors.forTime, WorkoutColors.light.forTime);
            expect(colors.tabata, WorkoutColors.light.tabata);
            expect(colors.emom, WorkoutColors.light.emom);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: AppThemeData.dark(),
        home: Builder(
          builder: (context) {
            final colors = context.workoutColors;
            expect(colors.amrap, WorkoutColors.dark.amrap);
            expect(colors.forTime, WorkoutColors.dark.forTime);
            expect(colors.tabata, WorkoutColors.dark.tabata);
            expect(colors.emom, WorkoutColors.dark.emom);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  });
}
