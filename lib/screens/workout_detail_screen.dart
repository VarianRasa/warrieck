import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../widgets/app_markdown.dart';
import '../models/workout.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_retention_provider.dart';
import '../widgets/animated_card.dart';
import '../constants/constants.dart';
import 'package:go_router/go_router.dart';
import '../screens/add_workout_screen.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';

class WorkoutDetailScreen extends ConsumerStatefulWidget {
  final String workoutId;

  const WorkoutDetailScreen({super.key, required this.workoutId});

  @override
  ConsumerState<WorkoutDetailScreen> createState() =>
      _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends ConsumerState<WorkoutDetailScreen> {
  void _editWorkout(BuildContext context, Workout workout, WidgetRef ref) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddWorkoutScreen(workoutToEdit: workout),
      ),
    ).then((_) {
      if (mounted) {
        ref.invalidate(workoutProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final workoutsAsyncValue = ref.watch(workoutProvider);

    return workoutsAsyncValue.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) => Scaffold(body: Center(child: Text('Error: $err'))),
      data: (workouts) {
        final matchingWorkouts = workouts.where(
          (w) => w.id == widget.workoutId,
        );
        if (matchingWorkouts.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Workout Details')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.spacing24),
                child: Text(
                  'Workout not found',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          );
        }
        final workout = matchingWorkouts.first;
        final retention = ref.watch(workoutRetentionProvider);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              workout.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            backgroundColor: Theme.of(context).colorScheme.surface,
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                tooltip: 'Edit Workout',
                onPressed: () => _editWorkout(context, workout, ref),
              ),
              IconButton(
                icon: Icon(
                  retention.favoriteIds.contains(workout.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                ),
                tooltip: retention.favoriteIds.contains(workout.id)
                    ? 'Remove favorite'
                    : 'Add favorite',
                onPressed: () => ref
                    .read(workoutRetentionProvider.notifier)
                    .toggleFavorite(workout.id),
              ),
              IconButton(
                icon: const Icon(Icons.play_arrow),
                tooltip: 'Start Workout',
                onPressed: () {
                  ref
                      .read(workoutRetentionProvider.notifier)
                      .recordRecent(workout.id);
                  switch (workout.type) {
                    case WorkoutType.amrap:
                      context.push(
                        '/workout-timer?id=${workout.id}&type=amrap',
                      );
                      break;
                    case WorkoutType.forTime:
                      context.push(
                        '/workout-timer?id=${workout.id}&type=fortime',
                      );
                      break;
                    case WorkoutType.tabata:
                      context.push(
                        '/workout-timer?id=${workout.id}&type=tabata',
                      );
                      break;
                    case WorkoutType.emom:
                      context.push('/workout-timer?id=${workout.id}&type=emom');
                      break;
                  }
                },
              ),
            ],
          ),
          body: AppPageShell(
            maxWidth: AppTheme.pageMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: workout.name,
                  subtitle: 'Review the plan, then start your session.',
                  icon: Icons.fitness_center,
                ),
                const SizedBox(height: AppTheme.spacing24),
                _buildWorkoutInfo(workout, context),
                const SizedBox(height: AppTheme.spacing24),
                _buildExercisesList(workout, context),
                const SizedBox(height: AppTheme.spacing32),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      switch (workout.type) {
                        case WorkoutType.amrap:
                          context.push(
                            '/workout-timer?id=${workout.id}&type=amrap',
                          );
                          break;
                        case WorkoutType.forTime:
                          context.push(
                            '/workout-timer?id=${workout.id}&type=fortime',
                          );
                          break;
                        case WorkoutType.tabata:
                          context.push(
                            '/workout-timer?id=${workout.id}&type=tabata',
                          );
                          break;
                        case WorkoutType.emom:
                          context.push(
                            '/workout-timer?id=${workout.id}&type=emom',
                          );
                          break;
                      }
                    },
                    child: const Text('Start Workout'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWorkoutInfo(Workout workout, BuildContext context) {
    return AnimatedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Details',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppTheme.spacing16),
          _buildInfoRow(
            'Type',
            workout.type.toString().split('.').last,
            context,
          ),
          _buildInfoRow(
            'Duration',
            '${workout.duration ~/ 60} minutes',
            context,
          ),
          if (workout.type == WorkoutType.tabata) ...[
            _buildInfoRow('Work Time', '${workout.workTime} seconds', context),
            _buildInfoRow('Rest Time', '${workout.restTime} seconds', context),
            _buildInfoRow('Rounds', workout.rounds.toString(), context),
          ] else if (workout.type == WorkoutType.emom) ...[
            _buildInfoRow(
              'Interval',
              '${workout.intervalTime} seconds',
              context,
            ),
            _buildInfoRow('Rounds', workout.rounds.toString(), context),
          ],
          const SizedBox(height: AppTheme.spacing8),
          Card.outlined(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacing12),
              child: MarkdownBody(
                data: workout.description,
                styleSheet: appMarkdownStyleSheet(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacing8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExercisesList(Workout workout, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Exercises',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppTheme.spacing16),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: workout.exercises.length,
          itemBuilder: (context, index) {
            final exercise = workout.exercises[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.spacing12),
              child: AnimatedCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Text(
                      exercise.description,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Wrap(
                      spacing: AppTheme.spacing8,
                      runSpacing: AppTheme.spacing8,
                      children: [
                        if (exercise.isTimed)
                          _buildExerciseDetail(
                            'Duration',
                            '${exercise.duration} seconds',
                            context,
                          )
                        else
                          _buildExerciseDetail(
                            'Reps',
                            exercise.reps.toString(),
                            context,
                          ),
                        _buildExerciseDetail(
                          'Sets',
                          exercise.sets.toString(),
                          context,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildExerciseDetail(
    String label,
    String value,
    BuildContext context,
  ) {
    return Chip(
      label: Text('$label: $value'),
      labelStyle: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
    );
  }
}
