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
import '../widgets/confirm_dialog.dart';
import '../widgets/section_header.dart';

class WorkoutDetailScreen extends ConsumerStatefulWidget {
  final String workoutId;

  const WorkoutDetailScreen({super.key, required this.workoutId});

  @override
  ConsumerState<WorkoutDetailScreen> createState() =>
      _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends ConsumerState<WorkoutDetailScreen> {
  String _typeLabel(WorkoutType type) {
    return switch (type) {
      WorkoutType.amrap => 'AMRAP',
      WorkoutType.forTime => 'FOR TIME',
      WorkoutType.tabata => 'TABATA',
      WorkoutType.emom => 'EMOM',
    };
  }

  String _categoryLabel(WorkoutCategory category) {
    final name = category.name;
    return name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return '0s';
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    if (minutes < 60) {
      return remainder == 0 ? '${minutes}m' : '${minutes}m ${remainder}s';
    }
    final hours = minutes ~/ 60;
    final minuteRemainder = minutes % 60;
    return minuteRemainder == 0 ? '${hours}h' : '${hours}h ${minuteRemainder}m';
  }

  void _startWorkout(BuildContext context, WidgetRef ref, Workout workout) {
    ref.read(workoutRetentionProvider.notifier).recordRecent(workout.id);
    final typeParam = switch (workout.type) {
      WorkoutType.amrap => 'amrap',
      WorkoutType.forTime => 'fortime',
      WorkoutType.tabata => 'tabata',
      WorkoutType.emom => 'emom',
    };
    context.push('/workout-timer?id=${workout.id}&type=$typeParam');
  }

  Future<void> _duplicateWorkout(
    BuildContext context,
    WidgetRef ref,
    Workout workout,
  ) async {
    try {
      await ref.read(workoutProvider.notifier).duplicateWorkout(workout.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${workout.name}" diduplikat'),
          action: SnackBarAction(
            label: 'LIHAT',
            onPressed: () => context.go('/'),
          ),
        ),
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menduplikasi: $error')));
    }
  }

  Future<void> _deleteWorkout(
    BuildContext context,
    WidgetRef ref,
    Workout workout,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus Workout',
      message:
          'Hapus "${workout.name}"? Riwayat latihan yang sudah tercatat '
          'tetap disimpan.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(workoutProvider.notifier).deleteWorkout(workout.id);
      if (!context.mounted) return;
      context.pop();
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menghapus: $error')));
    }
  }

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
      error: (err, stack) => Scaffold(
        appBar: AppBar(title: const Text('Workout Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacing24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: AppTheme.spacing16),
                Text('Gagal memuat workout: $err', textAlign: TextAlign.center),
                const SizedBox(height: AppTheme.spacing16),
                FilledButton.icon(
                  onPressed: () =>
                      ref.read(workoutProvider.notifier).loadWorkouts(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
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
                onPressed: () => _startWorkout(context, ref, workout),
              ),
              PopupMenuButton<String>(
                tooltip: 'Aksi lainnya',
                onSelected: (action) {
                  switch (action) {
                    case 'duplicate':
                      _duplicateWorkout(context, ref, workout);
                    case 'delete':
                      _deleteWorkout(context, ref, workout);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'duplicate',
                    child: ListTile(
                      leading: Icon(Icons.copy),
                      title: Text('Duplikat workout'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete),
                      title: Text('Hapus workout'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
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
                    onPressed: () => _startWorkout(context, ref, workout),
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
          _buildInfoRow('Type', _typeLabel(workout.type), context),
          _buildInfoRow('Category', _categoryLabel(workout.category), context),
          if (workout.type == WorkoutType.amrap)
            _buildInfoRow(
              'Duration',
              _formatDuration(workout.duration),
              context,
            )
          else if (workout.type == WorkoutType.forTime)
            _buildInfoRow(
              'Time cap',
              workout.duration == 0
                  ? 'No time cap'
                  : _formatDuration(workout.duration),
              context,
            ),
          if (workout.type == WorkoutType.tabata) ...[
            _buildInfoRow(
              'Work Time',
              _formatDuration(workout.workTime),
              context,
            ),
            _buildInfoRow(
              'Rest Time',
              _formatDuration(workout.restTime),
              context,
            ),
            _buildInfoRow('Rounds', workout.rounds.toString(), context),
          ] else if (workout.type == WorkoutType.emom) ...[
            _buildInfoRow(
              'Interval',
              _formatDuration(workout.intervalTime),
              context,
            ),
            _buildInfoRow('Rounds', workout.rounds.toString(), context),
          ],
          if (workout.transitionTime > 0)
            _buildInfoRow(
              'Transition',
              _formatDuration(workout.transitionTime),
              context,
            ),
          if (workout.restBetweenExercise > 0)
            _buildInfoRow(
              'Rest between exercises',
              _formatDuration(workout.restBetweenExercise),
              context,
            ),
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
                            _formatDuration(exercise.duration),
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
