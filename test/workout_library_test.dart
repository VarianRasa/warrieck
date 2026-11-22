import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warrieck/models/workout.dart';
import 'package:warrieck/providers/workout_provider.dart';
import 'package:warrieck/screens/my_exercises_screen.dart';
import 'package:warrieck/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('search and favorite filter narrow the workout library', (
    tester,
  ) async {
    final workouts = [
      Workout(
        id: 'strength',
        name: 'Morning Lift',
        description: 'Heavy barbell practice',
        type: WorkoutType.emom,
        exercises: const [],
        duration: 600,
        category: WorkoutCategory.strength,
      ),
      Workout(
        id: 'cardio',
        name: 'Quick Circuit',
        description: 'Fast bodyweight rounds',
        type: WorkoutType.forTime,
        exercises: const [],
        duration: 300,
        category: WorkoutCategory.cardio,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutProvider.overrideWith((ref) => _WorkoutNotifier(workouts)),
        ],
        child: MaterialApp(
          theme: AppThemeData.dark(),
          home: const MyExercisesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Morning Lift'), findsOneWidget);
    expect(find.text('Quick Circuit'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '  BARBELL ');
    await tester.pumpAndSettle();

    expect(find.text('Morning Lift'), findsOneWidget);
    expect(find.text('Quick Circuit'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Add favorite').first);
    await tester.tap(find.byTooltip('Add favorite').first);
    await tester.pumpAndSettle();
    final favoritesChip = find.widgetWithText(ChoiceChip, 'Favorites');
    await tester.ensureVisible(favoritesChip);
    await tester.tap(favoritesChip);
    await tester.pumpAndSettle();

    expect(find.text('Morning Lift'), findsOneWidget);
    expect(find.text('Quick Circuit'), findsNothing);
  });
}

class _WorkoutNotifier extends StateNotifier<AsyncValue<List<Workout>>>
    implements WorkoutNotifier {
  _WorkoutNotifier(List<Workout> workouts) : super(AsyncValue.data(workouts));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
