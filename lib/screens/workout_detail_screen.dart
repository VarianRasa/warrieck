import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../widgets/app_markdown.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_retention_provider.dart';
import '../constants/constants.dart';
import '../theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import '../screens/add_workout_screen.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/confirm_dialog.dart';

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
      loading: () => NeoScaffold(
        title: 'Workout Details',
        showBackButton: true,
        useHeaderBand: false,
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => NeoScaffold(
        title: 'Workout Details',
        showBackButton: true,
        useHeaderBand: false,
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
          return NeoScaffold(
            title: 'Workout Details',
            showBackButton: true,
            useHeaderBand: false,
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
        final isFavorite = retention.favoriteIds.contains(workout.id);
        final scheme = Theme.of(context).colorScheme;

        return NeoScaffold(
          title: workout.name,
          subtitle: 'Review the plan, then start your session.',
          showBackButton: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Edit Workout',
              onPressed: () => _editWorkout(context, workout, ref),
            ),
            IconButton(
              icon: Icon(
                isFavorite ? Icons.favorite : Icons.favorite_border,
                color: isFavorite ? scheme.error : null,
              ),
              tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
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
          body: AppPageShell(
            maxWidth: AppTheme.pageMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWorkoutInfo(workout, context),
                const SizedBox(height: AppTheme.spacing24),
                _buildExercisesList(workout, context),
                const SizedBox(height: AppTheme.spacing32),
                SizedBox(
                  width: double.infinity,
                  child: NeoPrimaryButton(
                    onPressed: () => _startWorkout(context, ref, workout),
                    icon: Icons.play_arrow,
                    label: 'Start Workout',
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
    final scheme = Theme.of(context).colorScheme;
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Details',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppTheme.spacing16),
          _buildInfoRow(
            'Type',
            _typeLabel(workout.type),
            context,
            valueColor: context.workoutColors.colorFor(workout.type.name),
          ),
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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTheme.spacing16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border.all(
                color: scheme.outlineVariant,
                width: AppTheme.borderWidth,
              ),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: MarkdownBody(
              data: workout.description,
              styleSheet: appMarkdownStyleSheet(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value,
    BuildContext context, {
    Color? valueColor,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacing8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: valueColor ?? theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExercisesList(Workout workout, BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Exercises',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spacing16),
          if (workout.exercises.isEmpty)
            Text(
              'No exercises yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            for (var i = 0; i < workout.exercises.length; i++)
              _buildExerciseRow(workout.exercises[i], context, i),
        ],
      ),
    );
  }

  Widget _buildExerciseRow(Exercise exercise, BuildContext context, int index) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = (index + 1).toString().padLeft(2, '0');
    return Padding(
      padding: EdgeInsets.only(
        bottom: index == 0 ? AppTheme.spacing16 : 0,
        top: index == 0 ? 0 : AppTheme.spacing16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border.all(
                color: scheme.outlineVariant,
                width: AppTheme.borderWidth,
              ),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Text(
              '${index + 1}'.padLeft(2, '0'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: AppTheme.spacing16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (exercise.description.trim().isNotEmpty) ...[
                  const SizedBox(height: AppTheme.spacing4),
                  Text(
                    exercise.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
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
          const SizedBox(width: AppTheme.spacing12),
          Text(
            count,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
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
