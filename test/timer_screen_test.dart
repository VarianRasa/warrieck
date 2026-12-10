import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/models/workout.dart';
import 'package:go_router/go_router.dart';
import 'package:warrieck/providers/workout_provider.dart';
import 'package:warrieck/screens/my_exercises_screen.dart';
import 'package:warrieck/screens/standalone_timer_screen.dart';
import 'package:warrieck/screens/workout_timer_screen.dart';
import 'package:warrieck/services/sync_backend.dart';
import 'package:warrieck/timer/timer_engine.dart';
import 'package:warrieck/widgets/app_page_shell.dart';
import 'package:warrieck/widgets/timer_display.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const wakelock = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      StandardMessageCodec(),
    );
    messenger.setMockMessageHandler(wakelock.name, (_) async {
      return const StandardMessageCodec().encodeMessage(<Object?>[null]);
    });
  });

  testWidgets('standalone countdown updates while the session is running', (
    tester,
  ) async {
    var current = DateTime(2025, 1, 1, 12);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: StandaloneTimerScreen(
            mode: TimerMode.amrap,
            savedTimerType: 'amrap',
            timerNow: () => current,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The studio layout puts Start below the setup panel, under the fold
    // of the default test surface; scroll it into view like a user would.
    await tester.ensureVisible(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pump();
    // The readout is printed twice by design: hero numerals + REMAINING cell.
    expect(find.text('01:00'), findsWidgets);

    current = current.add(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final updatedDisplay = tester.widget<TimerDisplay>(
      find.byType(TimerDisplay),
    );
    expect(updatedDisplay.time, '00:59');
    expect(updatedDisplay.supportingText, 'Elapsed 00:01');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('no-cap FOR TIME elapsed value updates while running', (
    tester,
  ) async {
    var current = DateTime(2025, 1, 1, 12);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: StandaloneTimerScreen(
            mode: TimerMode.forTime,
            savedTimerType: 'for_time',
            timerNow: () => current,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('No time cap'));
    await tester.tap(find.text('No time cap'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(
      tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
      '00:00',
    );

    current = current.add(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(
      tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
      '00:01',
    );
  });

  testWidgets('AMRAP setup countdown advances when started from the library', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const MyExercisesScreen(),
        ),
        GoRoute(
          path: '/amrap-setup',
          builder: (context, state) => const StandaloneTimerScreen(
            mode: TimerMode.amrap,
            savedTimerType: 'amrap',
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutProvider.overrideWith((ref) => _EmptyWorkoutNotifier()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('AMRAP'));
    await tester.tap(find.text('AMRAP'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('01:00'), findsWidgets);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:59'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets(
    'workout countdown and elapsed value update across pause/resume',
    (tester) async {
      var current = DateTime(2025, 1, 1, 12);
      final workout = Workout(
        id: 'timer-workout',
        name: 'One-minute AMRAP',
        description: '',
        type: WorkoutType.amrap,
        exercises: const [],
        duration: 60,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutProvider.overrideWith(
              (ref) => _TestWorkoutNotifier(workout),
            ),
          ],
          child: MaterialApp(
            home: WorkoutTimerScreen(
              workoutId: workout.id,
              timerNow: () => current,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(
        tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
        '00:00',
      );
      expect(find.text('01:00'), findsOneWidget);

      current = current.add(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(
        tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
        '00:01',
      );
      expect(find.text('00:59'), findsOneWidget);

      await tester.tap(find.text('Pause'));
      await tester.pump();
      current = current.add(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));
      expect(
        tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
        '00:01',
      );
      expect(find.text('00:59'), findsOneWidget);

      await tester.tap(find.text('Start'));
      await tester.pump();
      current = current.add(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(
        tester.widget<TimerDisplay>(find.byType(TimerDisplay)).time,
        '00:02',
      );
      expect(find.text('00:58'), findsOneWidget);
    },
  );

  testWidgets('wide setup divider spans the full settings column', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: StandaloneTimerScreen(
            mode: TimerMode.tabata,
            savedTimerType: 'tabata',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final dividerRect = tester.getRect(
      find.byKey(const Key('timer-setup-divider')),
    );
    final previewRect = tester.getRect(find.byType(TimerDisplay));
    final startRect = tester.getRect(
      find.widgetWithText(FilledButton, 'Start'),
    );
    final panelRect = tester.getRect(
      find.widgetWithText(NeoPanel, 'Interval Setup'),
    );
    // The hairline divides readout from settings, so it runs from the top
    // of the readout column (the phase chip printed above the clock well
    // in the studio layout) to the bottom of the taller of the two columns
    // (the settings panel) instead of ending at a fixed height. Reset and
    // Start now live inside the left display column, left of the hairline.
    expect(dividerRect.top, lessThanOrEqualTo(previewRect.top));
    expect(startRect.right, lessThanOrEqualTo(dividerRect.left));
    expect(dividerRect.bottom, closeTo(panelRect.bottom, 1));
    expect(dividerRect.height, greaterThan(previewRect.height));
  });
}

class _EmptyWorkoutNotifier extends WorkoutNotifier {
  _EmptyWorkoutNotifier() : super(_TestSyncBackend(), autoLoad: false) {
    state = const AsyncValue.data([]);
  }
}

class _TestWorkoutNotifier extends WorkoutNotifier {
  _TestWorkoutNotifier(Workout workout)
    : super(_TestSyncBackend(), autoLoad: false) {
    state = AsyncValue.data([workout]);
  }
}

class _TestSyncBackend implements SyncBackend {
  @override
  bool get isAvailable => false;

  @override
  Future<T> runLocalMutation<T>(Future<T> Function() mutation) => mutation();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
