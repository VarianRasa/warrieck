import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/data/latest.dart' as tz;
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
import 'models/workout.dart';
import 'timer/timer_engine.dart';
import 'providers/theme_provider.dart';
import 'theme/app_theme.dart';

// Navigasi global untuk deep linking
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// Instance dari services
final notificationService = NotificationService();
final wakelockService = WakelockService();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones(); // Inisialisasi timezone

  // Firebase bersifat optional: aplikasi tetap dapat berjalan dengan data lokal
  // jika konfigurasi platform belum tersedia atau perangkat sedang offline.
  await BackendService().initialize();

  // Inisialisasi services
  await notificationService.init();
  await notificationService.requestNotificationPermissions();
  await notificationService.restoreScheduledReminders();

  // Inisialisasi wakelock service
  await wakelockService.init();

  // Setup callbacks untuk navigasi dari notifikasi
  notificationService.onNotificationTap = (payload) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    GoRouter.of(context).go(payload ?? '/');
  };

  notificationService.onActionTap = (actionId, payload) {
    if (actionId != NotificationService.startWorkoutActionId) return;
    final context = navigatorKey.currentContext;
    if (context == null) return;
    GoRouter.of(context).go(payload ?? '/');
  };

  runApp(const ProviderScope(child: MyApp()));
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
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const MyExercisesScreen(),
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const WorkoutHistoryScreen(),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
            ),
          ),
          GoRoute(
            path: '/add-workout',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: AddWorkoutScreen(workoutToEdit: state.extra as Workout?),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
            ),
          ),
          GoRoute(
            path: '/amrap-setup',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const StandaloneTimerScreen(
                mode: TimerMode.amrap,
                savedTimerType: 'amrap',
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1.0, 0.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    );
                  },
            ),
          ),
          GoRoute(
            path: '/for-time-setup',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const StandaloneTimerScreen(
                mode: TimerMode.forTime,
                savedTimerType: 'for_time',
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1.0, 0.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    );
                  },
            ),
          ),
          GoRoute(
            path: '/tabata-setup',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const StandaloneTimerScreen(
                mode: TimerMode.tabata,
                savedTimerType: 'tabata',
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1.0, 0.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    );
                  },
            ),
          ),
          GoRoute(
            path: '/emom-setup',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const StandaloneTimerScreen(
                mode: TimerMode.emom,
                savedTimerType: 'emom',
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1.0, 0.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    );
                  },
            ),
          ),
          GoRoute(
            path: '/workout-detail/:id',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: WorkoutDetailScreen(
                workoutId: state.pathParameters['id'] ?? '',
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
            ),
          ),
          GoRoute(
            path: '/workout-timer',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: WorkoutTimerScreen(
                workoutId: state.uri.queryParameters['id'],
                initialDuration: int.tryParse(
                  state.uri.queryParameters['duration'] ?? '0',
                ),
                type: state.uri.queryParameters['type'],
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
            ),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: const SettingsScreen(),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
            ),
          ),
        ],
      ),
    );
  }
}
