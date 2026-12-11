import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'constants/constants.dart';
import 'services/notification_service.dart';
import 'services/wakelock_service.dart';
import 'services/backend_service.dart';
import 'screens/my_exercises_screen.dart';
import 'screens/add_workout_screen.dart';
import 'screens/workout_detail_screen.dart';
import 'screens/workout_timer_screen.dart';
import 'screens/standalone_timer_screen.dart';
import 'screens/workout_history_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/app_page_shell.dart';
import 'models/workout.dart';
import 'timer/timer_engine.dart';
import 'providers/theme_provider.dart';
import 'theme/app_theme.dart';

// Navigasi global untuk deep linking
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Shared fade route transition. When the user has requested reduced motion
/// (MediaQuery.disableAnimations), the page appears instantly instead.
Widget appFadeTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  return FadeTransition(opacity: animation, child: child);
}

/// Shared slide route transition for pushed detail routes (add-workout,
/// workout-detail, workout-timer). The incoming page settles in from a
/// short 24px offset while fading — a firm "next screen" cue without the
/// full-width sweep — and the outgoing page stays put, so the exit (150ms,
/// driven by [AppPageTransitionDuration.pageExit]) feels faster than the
/// entrance (200ms, driven by [AppPageTransitionDuration.pageEnter]).
///
/// Yields to reduced motion the same way as [appFadeTransition].
Widget appSlideTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 24 / 800),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// Durations for the pushed-detail route transition.
abstract final class AppPageTransitionDuration {
  static const Duration pageEnter = AppTheme.pageEnterDuration;
  static const Duration pageExit = AppTheme.pageExitDuration;
}

/// Fade for branch-root pages (dashboard, history, settings, every timer
/// setup mode). Branch switches cross-fade only the workspace inside the
/// persistent shell, so the rail/bottom bar never flickers; the timer
/// modes share one branch, so switching AMRAP ↔ TABATA ↔ … is the same
/// calm fade instead of a full-width slide. Review note: the fade ramps
/// over the outer 60% of the animation so the page is fully legible well
/// before the transition formally ends.
Widget appFadePageTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  return FadeTransition(
    opacity: Tween<double>(begin: 0.35, end: 1).animate(
      CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
      ),
    ),
    child: child,
  );
}

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppTheme.pageEnterDuration,
    reverseTransitionDuration: AppTheme.pageExitDuration,
    transitionsBuilder: appFadePageTransition,
  );
}

CustomTransitionPage<void> _slidePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppTheme.pageEnterDuration,
    reverseTransitionDuration: AppTheme.pageExitDuration,
    transitionsBuilder: appSlideTransition,
  );
}

/// One interval-timer setup route for [mode]/[savedTimerType]. All four
/// modes live in the timer branch so switching them cross-fades in place.
GoRoute _timerModeRoute({
  required String path,
  required TimerMode mode,
  required String savedTimerType,
}) {
  return GoRoute(
    path: path,
    pageBuilder: (context, state) => _fadePage(
      state,
      StandaloneTimerScreen(mode: mode, savedTimerType: savedTimerType),
    ),
  );
}

// Instance dari services
final notificationService = NotificationService();
final wakelockService = WakelockService();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones(); // Inisialisasi timezone database

  // Setup callbacks untuk navigasi dari notifikasi sebelum init agar tap
  // yang datang sangat awal tidak hilang. Izin notifikasi TIDAK diminta
  // di sini: startup tanpa prompt; izin diminta dengan rationale saat
  // pengguna mengaktifkan reminder di Settings.
  notificationService.onNotificationTap = (payload) {
    _navigateToPayload(payload ?? '/');
  };

  notificationService.onActionTap = (actionId, payload) {
    if (actionId != NotificationService.startWorkoutActionId) return;
    _navigateToPayload(payload ?? '/');
  };

  // Firebase bersifat optional: aplikasi tetap dapat berjalan dengan data lokal
  // jika konfigurasi platform belum tersedia atau perangkat sedang offline.
  await BackendService().initialize();

  // Inisialisasi services (termasuk timezone lokal yang benar)
  await notificationService.init();
  await notificationService.restoreScheduledReminders();

  // Inisialisasi wakelock service
  await wakelockService.init();

  runApp(const ProviderScope(child: MyApp()));

  // Tap pada notifikasi saat app mati (cold start) tidak memicu callback
  // di atas; baca payload peluncuran dan navigasikan setelah frame pertama.
  await _handleLaunchPayload();
}

void _navigateToPayload(String payload) {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  GoRouter.of(context).go(payload);
}

Future<void> _handleLaunchPayload() async {
  final payload = await notificationService.consumeLaunchPayload();
  if (payload == null) return;
  for (var attempt = 0; attempt < 30; attempt++) {
    if (navigatorKey.currentContext != null) {
      _navigateToPayload(payload);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Warrieck',
      debugShowCheckedModeBanner: false,
      theme: AppThemeData.light(),
      darkTheme: AppThemeData.dark(),
      themeMode: themeMode,
      routerConfig: GoRouter(
        navigatorKey: navigatorKey,
        initialLocation: '/',
        // The four rail sections are shell branches: the persistent
        // [NeoShell] chrome is built once and survives every switch, while
        // each branch keeps its own navigator (and scroll/state) alive in
        // an IndexedStack switched with a calm workspace fade. Detail and
        // form routes are pushed inside their branch so they slide in over
        // the section they belong to and pop back to it.
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                NeoShell(navigationShell: navigationShell),
            branches: [
              // Dashboard — routines home; detail/form routes push here.
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    pageBuilder: (context, state) =>
                        _fadePage(state, const MyExercisesScreen()),
                    routes: [
                      GoRoute(
                        path: 'add-workout',
                        pageBuilder: (context, state) => _slidePage(
                          state,
                          AddWorkoutScreen(
                            workoutToEdit: state.extra as Workout?,
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'workout-detail/:id',
                        pageBuilder: (context, state) => _slidePage(
                          state,
                          WorkoutDetailScreen(
                            workoutId: state.pathParameters['id'] ?? '',
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'workout-timer',
                        pageBuilder: (context, state) => _slidePage(
                          state,
                          WorkoutTimerScreen(
                            workoutId: state.uri.queryParameters['id'],
                            initialDuration: int.tryParse(
                              state.uri.queryParameters['duration'] ?? '0',
                            ),
                            type: state.uri.queryParameters['type'],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Interval Timer — all four modes in ONE branch so switching
              // formats cross-fades in place instead of sliding full-width.
              StatefulShellBranch(
                routes: [
                  _timerModeRoute(
                    path: '/amrap-setup',
                    mode: TimerMode.amrap,
                    savedTimerType: 'amrap',
                  ),
                  _timerModeRoute(
                    path: '/for-time-setup',
                    mode: TimerMode.forTime,
                    savedTimerType: 'for_time',
                  ),
                  _timerModeRoute(
                    path: '/tabata-setup',
                    mode: TimerMode.tabata,
                    savedTimerType: 'tabata',
                  ),
                  _timerModeRoute(
                    path: '/emom-setup',
                    mode: TimerMode.emom,
                    savedTimerType: 'emom',
                  ),
                ],
              ),
              // Workout History.
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/history',
                    pageBuilder: (context, state) =>
                        _fadePage(state, const WorkoutHistoryScreen()),
                  ),
                ],
              ),
              // Settings.
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/settings',
                    pageBuilder: (context, state) =>
                        _fadePage(state, const SettingsScreen()),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
