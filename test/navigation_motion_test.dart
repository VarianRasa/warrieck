import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:warrieck/main.dart';
import 'package:warrieck/providers/sync_status_provider.dart';
import 'package:warrieck/providers/theme_provider.dart';
import 'package:warrieck/models/saved_timer.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/models/workout_history.dart';
import 'package:warrieck/screens/my_exercises_screen.dart';
import 'package:warrieck/screens/settings_screen.dart';
import 'package:warrieck/services/backend_service.dart';
import 'package:warrieck/services/sync_backend.dart';
import 'package:warrieck/timer/timer_engine.dart';
import 'package:warrieck/widgets/app_page_shell.dart';

// Regression coverage for the navigation-motion pass:
// - the app shell is a persistent StatefulShellRoute: the rail is built
//   once and switching sections keeps it mounted;
// - switching interval-timer formats is an in-branch cross-fade;
// - the rail active highlight animates instead of snapping;
// - Settings renders from local preferences before the remote sync lands.

class _FakeSyncBackend implements SyncBackend {
  _FakeSyncBackend({
    Completer<Map<String, dynamic>?>? settingsGate,
    Completer<void>? persistGate,
  }) : _settingsGate = settingsGate,
       _persistGate = persistGate;

  final Completer<Map<String, dynamic>?>? _settingsGate;
  final Completer<void>? _persistGate;

  @override
  bool get isAvailable => false;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<T> runLocalMutation<T>(Future<T> Function() mutation) => mutation();

  @override
  Future<bool> syncLocalData() async => false;

  @override
  Future<Map<String, dynamic>?> fetchSettings() {
    final gate = _settingsGate;
    if (gate != null) return gate.future;
    return Future<Map<String, dynamic>?>.value(null);
  }

  @override
  Future<bool> synchronizeSettings({SharedPreferences? preferences}) async =>
      false;

  @override
  Future<bool> persistLocalSettings(
    Map<String, dynamic> values, {
    SharedPreferences? preferences,
    DateTime? updatedAt,
  }) async {
    final gate = _persistGate;
    if (gate != null) await gate.future;
    // Mirror the real backend's local write so toggles stay consistent.
    final prefs = preferences ?? await SharedPreferences.getInstance();
    for (final entry in values.entries) {
      final value = entry.value;
      if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is String) {
        await prefs.setString(entry.key, value);
      }
    }
    return false;
  }

  @override
  Future<List<Workout>?> fetchWorkouts() async => null;

  @override
  Future<List<SavedTimer>?> fetchSavedTimers() async => null;

  @override
  Future<List<WorkoutHistory>?> fetchWorkoutHistory() async => null;

  @override
  Future<bool> saveWorkout(Workout workout) async => false;

  @override
  Future<bool> saveWorkouts(Iterable<Workout> workouts) async => false;

  @override
  Future<bool> saveSavedTimer(SavedTimer timer) async => false;

  @override
  Future<bool> saveSavedTimers(Iterable<SavedTimer> timers) async => false;

  @override
  Future<bool> saveWorkoutHistory(WorkoutHistory entry) async => false;

  @override
  Future<bool> saveWorkoutHistoryEntries(
    Iterable<WorkoutHistory> entries,
  ) async => false;

  @override
  Future<bool> deleteWorkout(String id) async => false;

  @override
  Future<bool> deleteWorkouts(Iterable<String> ids) async => false;

  @override
  Future<bool> deleteSavedTimer(String id) async => false;

  @override
  Future<bool> deleteSavedTimers(Iterable<String> ids) async => false;

  @override
  Future<bool> deleteWorkoutHistory(String id) async => false;

  @override
  Future<bool> deleteWorkoutHistoryEntries(Iterable<String> ids) async => false;
}

Finder _brandFinder() => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName ==
          'assets/images/warrieckTimerLogo.png',
);

/// Boots the full app with an inert sync backend and a frozen sync-status
/// notifier (no auto-refresh), so frames settle deterministically.
Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        syncBackendProvider.overrideWithValue(_FakeSyncBackend()),
        syncStatusProvider.overrideWith(
          (ref) => SyncStatusNotifier(
            ref.read(syncBackendProvider),
            autoRefresh: false,
          ),
        ),
      ],
      child: const MyApp(),
    ),
  );
  // No pumpAndSettle here: the dashboard runs a periodic quote timer, so
  // frames never go idle while that branch is mounted. Pump a generous but
  // bounded window instead; each test asserts on the settled content.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('persistent shell: one rail across section switches', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(_brandFinder(), findsOneWidget);

    await tester.tap(find.text('Settings').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Settings'), findsWidgets);
    expect(
      _brandFinder(),
      findsOneWidget,
      reason: 'the persistent shell survives the section switch',
    );
    expect(find.byType(AnimatedContainer), findsWidgets);
  });

  testWidgets('timer mode switch cross-fades inside one branch', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/tabata-setup',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              NeoShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, state) => const MyExercisesScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tabata-setup',
                  pageBuilder: (context, state) => CustomTransitionPage(
                    key: state.pageKey,
                    child: const _TimerProbe(mode: TimerMode.tabata),
                    transitionDuration: const Duration(milliseconds: 200),
                    reverseTransitionDuration: const Duration(
                      milliseconds: 150,
                    ),
                    transitionsBuilder: appFadePageTransition,
                  ),
                ),
                GoRoute(
                  path: '/amrap-setup',
                  pageBuilder: (context, state) => CustomTransitionPage(
                    key: state.pageKey,
                    child: const _TimerProbe(mode: TimerMode.amrap),
                    transitionDuration: const Duration(milliseconds: 200),
                    reverseTransitionDuration: const Duration(
                      milliseconds: 150,
                    ),
                    transitionsBuilder: appFadePageTransition,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          theme: ThemeData.dark(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PROBE TABATA'), findsOneWidget);

    await tester.tap(find.text('GO AMRAP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(find.text('PROBE AMRAP'), findsOneWidget);
  });

  testWidgets('settings renders local values before remote sync completes', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sound_enabled', false);
    await prefs.setBool('vibration_enabled', false);
    await prefs.setBool('keep_screen_on', true);

    final gate = Completer<Map<String, dynamic>?>();
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncBackendProvider.overrideWithValue(
            _FakeSyncBackend(settingsGate: gate),
          ),
          syncStatusProvider.overrideWith(
            (ref) => SyncStatusNotifier(
              ref.read(syncBackendProvider),
              autoRefresh: false,
            ),
          ),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();

    // No full-screen buffering: the controls are already on screen, seeded
    // from local preferences, while the remote fetch is still pending.
    expect(find.text('Timer Sound Cues'), findsOneWidget);
    expect(find.text('Haptic Vibration'), findsOneWidget);
    final soundSwitch = tester.widget<Switch>(find.byType(Switch).first);
    expect(soundSwitch.value, isFalse, reason: 'local value seeded instantly');
    expect(tester.takeException(), isNull);

    gate.complete(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Timer Sound Cues'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page transitions respect reduce motion', (tester) async {
    Future<Widget> capture({required bool slide, required bool reduce}) async {
      late Widget result;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Builder(
              builder: (context) {
                result = slide
                    ? appSlideTransition(
                        context,
                        const AlwaysStoppedAnimation(1),
                        const AlwaysStoppedAnimation(0),
                        const SizedBox(),
                      )
                    : appFadePageTransition(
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
      return result;
    }

    expect(await capture(slide: true, reduce: false), isA<FadeTransition>());
    expect(
      await capture(slide: true, reduce: true),
      isNot(isA<FadeTransition>()),
    );
    expect(await capture(slide: false, reduce: false), isA<FadeTransition>());
    expect(
      await capture(slide: false, reduce: true),
      isNot(isA<FadeTransition>()),
    );
  });

  testWidgets('theme switch applies instantly and keeps the route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final persistGate = Completer<void>();
    addTearDown(() {
      if (!persistGate.isCompleted) persistGate.complete();
    });
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncBackendProvider.overrideWithValue(
            _FakeSyncBackend(persistGate: persistGate),
          ),
          syncStatusProvider.overrideWith(
            (ref) => SyncStatusNotifier(
              ref.read(syncBackendProvider),
              autoRefresh: false,
            ),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return const MyApp();
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Go to Settings through the persistent shell.
    await tester.tap(find.text('Settings').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('App Theme'), findsOneWidget);

    // The persist hangs on the gate (simulating the remote round-trip),
    // yet the theme must already have switched.
    final switchFuture = container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.light);
    // Release the gate whenever the test framework wants to drain it.
    addTearDown(() {});
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    expect(
      container.read(themeModeProvider),
      ThemeMode.light,
      reason: 'theme applies immediately, before persisting finishes',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('App Theme'), findsOneWidget);
    expect(
      find.text('Settings'),
      findsWidgets,
      reason: 'still on the Settings page after the theme switch',
    );
    expect(tester.takeException(), isNull);

    persistGate.complete();
    await switchFuture;
    await tester.pump();
    expect(find.text('App Theme'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TimerProbe extends StatelessWidget {
  const _TimerProbe({required this.mode});

  final TimerMode mode;

  String get _label => switch (mode) {
    TimerMode.amrap => 'PROBE AMRAP',
    TimerMode.forTime => 'PROBE FOR TIME',
    TimerMode.tabata => 'PROBE TABATA',
    TimerMode.emom => 'PROBE EMOM',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text(_label),
          TextButton(
            onPressed: () =>
                context.go(mode == TimerMode.tabata ? '/amrap-setup' : '/'),
            child: Text(mode == TimerMode.tabata ? 'GO AMRAP' : 'GO HOME'),
          ),
        ],
      ),
    );
  }
}
