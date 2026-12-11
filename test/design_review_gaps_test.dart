import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:warrieck/main.dart';
import 'package:warrieck/models/exercise.dart';
import 'package:warrieck/timer/timer_engine.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/models/workout_history.dart';
import 'package:warrieck/providers/workout_history_provider.dart';
import 'package:warrieck/providers/workout_provider.dart';
import 'package:warrieck/screens/add_workout_screen.dart';
import 'package:warrieck/screens/my_exercises_screen.dart';
import 'package:warrieck/screens/standalone_timer_screen.dart';
import 'package:warrieck/screens/workout_detail_screen.dart';
import 'package:warrieck/screens/workout_history_screen.dart';
import 'package:warrieck/services/sync_backend.dart';
import 'package:warrieck/theme/app_theme.dart';

// Fixtures for the design-review gap matrix (G-01..G-05). Dates are fixed
// local values so the filled-state renders are deterministic; only the
// date-independent statistics (sessions, completed, total time) are asserted.

final _seedRoutine = Workout(
  id: 'seed-tabata-classic',
  name: 'Tabata Classic',
  description: '20s on / 10s off. Eight rounds, short transitions.',
  type: WorkoutType.tabata,
  exercises: [
    Exercise(
      id: 'seed-ex-burpee',
      name: 'Burpee',
      description: 'Chest to deck, jump and clap overhead.',
      isTimed: true,
      duration: 40,
      sets: 1,
    ),
    Exercise(
      id: 'seed-ex-push-up',
      name: 'Push-Up',
      description: 'Body straight, chest to floor.',
      reps: 12,
      sets: 3,
    ),
  ],
  duration: 240,
  rounds: 8,
  workTime: 20,
  restTime: 10,
  category: WorkoutCategory.hiit,
  transitionTime: 10,
);

final _seedHistory = <WorkoutHistory>[
  WorkoutHistory(
    id: 'seed-history-tabata-1',
    workoutId: 'seed-tabata-classic',
    workoutName: 'Tabata Classic',
    workoutType: 'tabata',
    workoutSnapshot: const {'name': 'Tabata Classic', 'type': 'tabata'},
    completedAt: DateTime(2025, 1, 2, 8),
    startedAt: DateTime(2025, 1, 2, 7, 56),
    duration: 240,
    totalRounds: 8,
    status: WorkoutHistoryStatus.completed,
    score: const {'rounds': 8},
    completedExercises: const ['seed-ex-burpee', 'seed-ex-push-up'],
    notes: 'All 8 rounds done.',
  ),
  WorkoutHistory(
    id: 'seed-history-amrap-1',
    workoutId: 'seed-amrap-engine',
    workoutName: 'Morning Engine',
    workoutType: 'amrap',
    workoutSnapshot: const {'name': 'Morning Engine', 'type': 'amrap'},
    completedAt: DateTime(2025, 1, 1, 8),
    startedAt: DateTime(2025, 1, 1, 7, 55),
    duration: 300,
    totalRounds: 3,
    status: WorkoutHistoryStatus.finishedEarly,
    score: const {'rounds': 3, 'reps': 9},
    completedExercises: const ['seed-ex-burpee'],
    notes: 'Stopped early after round 3.',
  ),
];

class _FakeSyncBackend implements SyncBackend {
  @override
  bool get isAvailable => false;

  @override
  Future<T> runLocalMutation<T>(Future<T> Function() mutation) => mutation();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeededWorkoutNotifier extends WorkoutNotifier {
  _SeededWorkoutNotifier(List<Workout> workouts)
    : super(_FakeSyncBackend(), autoLoad: false) {
    state = AsyncValue.data(workouts);
  }
}

class _SeededHistoryNotifier extends WorkoutHistoryNotifier {
  _SeededHistoryNotifier(List<WorkoutHistory> entries)
    : super(_FakeSyncBackend(), autoLoad: false) {
    state = AsyncValue.data(entries);
  }
}

double _linearChannel(double value) {
  return value <= 0.03928
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(Color color) =>
    0.2126 * _linearChannel(color.r) +
    0.7152 * _linearChannel(color.g) +
    0.0722 * _linearChannel(color.b);

double _contrast(Color a, Color b) {
  final first = _luminance(a);
  final second = _luminance(b);
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

Future<void> _pumpSeeded(
  WidgetTester tester,
  Widget home, {
  ThemeMode themeMode = ThemeMode.dark,
  Locale locale = const Locale('en', 'US'),
  double textScale = 1.0,
  Size size = const Size(1280, 800),
  TextDirection textDirection = TextDirection.ltr,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        workoutProvider.overrideWith(
          (ref) => _SeededWorkoutNotifier([_seedRoutine]),
        ),
        workoutHistoryProvider.overrideWith(
          (ref) => _SeededHistoryNotifier(_seedHistory),
        ),
      ],
      child: MaterialApp(
        theme: AppThemeData.light(),
        darkTheme: AppThemeData.dark(),
        themeMode: themeMode,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(textDirection: textDirection, child: child!),
        ),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('G-01 token contrast (both themes)', () {
    for (final entry in <String, ThemeData>{
      'light': AppThemeData.light(),
      'dark': AppThemeData.dark(),
    }.entries) {
      final scheme = entry.value.colorScheme;
      final ground = entry.value.scaffoldBackgroundColor;
      test('${entry.key} scheme pairs meet WCAG AA', () {
        final textPairs = <String, (Color, Color)>{
          'onSurface/surface': (scheme.onSurface, scheme.surface),
          'onSurface/ground': (scheme.onSurface, ground),
          'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
          'onSurfaceVariant/ground': (scheme.onSurfaceVariant, ground),
          'onPrimary/primary': (scheme.onPrimary, scheme.primary),
          'onPrimaryContainer/primaryContainer': (
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          ),
          'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
          'primary-as-foreground/surface': (scheme.primary, scheme.surface),
          'primary-as-foreground/ground': (scheme.primary, ground),
          'secondary-as-foreground/surface': (scheme.secondary, scheme.surface),
          'error/surface': (scheme.error, scheme.surface),
        };
        textPairs.forEach((name, pair) {
          expect(
            _contrast(pair.$1, pair.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} $name must reach 4.5:1',
          );
        });
        expect(
          _contrast(scheme.outline, scheme.surface),
          greaterThanOrEqualTo(3.0),
          reason: '${entry.key} outline must reach 3:1 for components',
        );
      });
    }
  });

  group('G-02 filled states render', () {
    testWidgets('history shows stats, rows and status labels', (tester) async {
      await _pumpSeeded(tester, const WorkoutHistoryScreen());

      expect(find.text('TOTAL SESSIONS'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('COMPLETED'), findsWidgets);
      expect(find.text('STOPPED EARLY'), findsOneWidget);
      expect(find.text('Morning Engine'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('workout detail shows seeded routine and exercises', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const WorkoutDetailScreen(workoutId: 'seed-tabata-classic'),
      );

      expect(find.text('Tabata Classic'), findsWidgets);
      expect(find.text('Burpee'), findsWidgets);
      expect(find.text('Push-Up'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dashboard lists the seeded routine', (tester) async {
      await _pumpSeeded(tester, const MyExercisesScreen());

      expect(find.text('Tabata Classic'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('G-01 light mode renders without overflow', () {
    testWidgets('timer setup in light mode', (tester) async {
      await _pumpSeeded(
        tester,
        const StandaloneTimerScreen(
          mode: TimerMode.tabata,
          savedTimerType: 'tabata',
        ),
        themeMode: ThemeMode.light,
      );

      expect(find.text('TABATA'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('filled history in light mode', (tester) async {
      await _pumpSeeded(
        tester,
        const WorkoutHistoryScreen(),
        themeMode: ThemeMode.light,
      );

      expect(find.text('TOTAL SESSIONS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('G-03 text scale and RTL', () {
    testWidgets('timer setup at 200% text scale on a tablet surface', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const StandaloneTimerScreen(
          mode: TimerMode.tabata,
          savedTimerType: 'tabata',
        ),
        textScale: 2.0,
        size: const Size(820, 1180),
      );

      expect(tester.takeException(), isNull);
      final tabs = find.byKey(const ValueKey('timer-mode-tabs'));
      expect(tabs, findsOneWidget);
      expect(
        find.descendant(of: tabs, matching: find.byType(FittedBox)),
        findsNothing,
        reason: 'mode tab labels must grow/scroll, never shrink to fit',
      );
    });

    // The widget-test font (Ahem) gives every glyph a full em of width and
    // cannot break long words, so at 390px wide the 200% scale overflows
    // label/value rows for font-metric reasons that do not occur with the
    // real fonts. The tablet tier is asserted here; phone-width behavior is
    // covered by the TimerPageShell clamp fix (no invalid constraints) and
    // the 1.0x browser QA captures. The remaining phone-width@200% rows are
    // recorded in the sign-off backlog for an on-device pass.
    testWidgets('dashboard at 200% text scale on a tablet surface', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const MyExercisesScreen(),
        textScale: 2.0,
        size: const Size(820, 1180),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('filled history at 200% text scale on a tablet surface', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const WorkoutHistoryScreen(),
        textScale: 2.0,
        size: const Size(820, 1180),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('timer setup renders in an RTL locale', (tester) async {
      await _pumpSeeded(
        tester,
        const StandaloneTimerScreen(
          mode: TimerMode.tabata,
          savedTimerType: 'tabata',
        ),
        locale: const Locale('ar'),
        size: const Size(820, 1180),
        textDirection: TextDirection.rtl,
      );

      expect(find.text('TABATA'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('G-04 tap targets and semantics', () {
    testWidgets('mode segments are at least 44px tall and announced', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const StandaloneTimerScreen(
          mode: TimerMode.tabata,
          savedTimerType: 'tabata',
        ),
      );

      final tabata = find.text('TABATA');
      expect(tabata, findsWidgets);
      final segment = find.ancestor(
        of: tabata.first,
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(segment).height, greaterThanOrEqualTo(44));

      final semantics = tester.getSemantics(tabata.first);
      expect(
        semantics,
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          label: 'TABATA',
        ),
      );
    });

    testWidgets('inactive mode segment exposes button semantics', (
      tester,
    ) async {
      await _pumpSeeded(
        tester,
        const StandaloneTimerScreen(
          mode: TimerMode.tabata,
          savedTimerType: 'tabata',
        ),
      );

      final amrap = tester.getSemantics(find.text('AMRAP').first);
      expect(
        amrap,
        matchesSemantics(
          isButton: true,
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
    });

    testWidgets('expanded rail links are 44px targets with selected state', (
      tester,
    ) async {
      await _pumpSeeded(tester, const MyExercisesScreen());

      final dashboard = find.text('Dashboard').first;
      final link = find.ancestor(of: dashboard, matching: find.byType(InkWell));
      expect(tester.getSize(link).height, greaterThanOrEqualTo(44));
      final semantics = tester.getSemantics(dashboard);
      expect(
        semantics,
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          label: 'Dashboard',
        ),
      );
    });

    testWidgets('workout type segment is a 44px+ selected button', (
      tester,
    ) async {
      await _pumpSeeded(tester, const AddWorkoutScreen());

      final finder = find.text('TABATA').first;
      expect(finder, findsWidgets);
      final segment = find.ancestor(of: finder, matching: find.byType(InkWell));
      expect(tester.getSize(segment).height, greaterThanOrEqualTo(44));
      final semantics = tester.getSemantics(finder);
      expect(
        semantics,
        matchesSemantics(
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('filter chips are at least 44px tall', (tester) async {
      await _pumpSeeded(tester, const MyExercisesScreen());

      final chip = find.widgetWithText(ChoiceChip, 'All').first;
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
    });
  });

  group('G-05 reduce motion gates route transitions', () {
    // Assert on the widget the transition builders return, captured in a
    // variable: searching the tree would also match the host MaterialApp's
    // own page transitions.
    Future<Widget> captureTransition(
      WidgetTester tester, {
      required bool disableAnimations,
      required bool slide,
    }) async {
      Widget? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: Builder(
              builder: (context) {
                captured = slide
                    ? appSlideTransition(
                        context,
                        const AlwaysStoppedAnimation(1),
                        const AlwaysStoppedAnimation(0),
                        const SizedBox(),
                      )
                    : appFadeTransition(
                        context,
                        const AlwaysStoppedAnimation(1),
                        const AlwaysStoppedAnimation(0),
                        const SizedBox(),
                      );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      return captured!;
    }

    testWidgets('slide transition yields to reduce motion', (tester) async {
      final widget = await captureTransition(
        tester,
        disableAnimations: true,
        slide: true,
      );
      expect(widget, isNot(isA<SlideTransition>()));
    });

    testWidgets('fade transition yields to reduce motion', (tester) async {
      final widget = await captureTransition(
        tester,
        disableAnimations: true,
        slide: false,
      );
      expect(widget, isNot(isA<FadeTransition>()));
    });

    testWidgets('transitions animate when reduce motion is off', (
      tester,
    ) async {
      // The slide route transition is now a fade carrying a short settle:
      // the outermost widget is the FadeTransition, with the SlideTransition
      // as its child. Either way it must animate when motion is allowed.
      final widget = await captureTransition(
        tester,
        disableAnimations: false,
        slide: true,
      );
      expect(widget, isA<FadeTransition>());
      expect(
        (widget as FadeTransition).child,
        isA<SlideTransition>(),
        reason: 'the pushed-detail settle still carries the slide',
      );
    });
  });
}
