import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../services/backup_service.dart';
import '../services/workout_statistics_service.dart';

import '../constants/constants.dart';
import '../models/workout.dart';
import '../models/workout_history.dart';
import '../providers/workout_history_provider.dart';
import '../providers/workout_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';

class WorkoutHistoryScreen extends ConsumerStatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  ConsumerState<WorkoutHistoryScreen> createState() =>
      _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends ConsumerState<WorkoutHistoryScreen> {
  final _searchController = TextEditingController();
  HistoryStatusFilter _status = HistoryStatusFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final historyAsyncValue = ref.watch(workoutHistoryProvider);
    final workoutsAsyncValue = ref.watch(workoutProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout History'),
        actions: [
          historyAsyncValue.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (history) {
              if (history.isEmpty) return const SizedBox.shrink();
              return Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: 'Export backup',
                    onPressed: () => _exportHistory(context),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_sweep),
                    color: colorScheme.error,
                    tooltip: 'Hapus semua riwayat',
                    onPressed: () => _showClearHistoryDialog(context, ref),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: historyAsyncValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (history) {
          final filteredHistory = WorkoutStatisticsService.filter(
            history,
            query: _searchController.text,
            status: _status,
          );
          if (history.isEmpty) {
            return _buildEmptyState(context);
          }

          return AppPageShell(
            maxWidth: AppTheme.pageMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Workout history',
                  subtitle: 'Look back at the work you have completed.',
                  icon: Icons.history,
                ),
                const SizedBox(height: AppTheme.spacing16),
                _buildSearchAndFilters(context),
                const SizedBox(height: AppTheme.spacing16),
                _buildSummaryHeader(context, filteredHistory),
                if (filteredHistory.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppTheme.spacing24),
                    child: Center(child: Text('No matching history entries')),
                  ),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredHistory.length,
                  itemBuilder: (context, index) {
                    final entry = filteredHistory[index];
                    return _buildHistoryCard(
                      context,
                      ref,
                      entry,
                      workoutsAsyncValue,
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchAndFilters(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            labelText: 'Search history',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppTheme.spacing8),
        DropdownButtonFormField<HistoryStatusFilter>(
          initialValue: _status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: const [
            DropdownMenuItem(
              value: HistoryStatusFilter.all,
              child: Text('All statuses'),
            ),
            DropdownMenuItem(
              value: HistoryStatusFilter.completed,
              child: Text('Completed'),
            ),
            DropdownMenuItem(
              value: HistoryStatusFilter.finishedEarly,
              child: Text('Finished early'),
            ),
            DropdownMenuItem(
              value: HistoryStatusFilter.abandoned,
              child: Text('Abandoned'),
            ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _status = value);
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacing24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppTheme.spacing16),
            Text(
              'No workout history yet',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppTheme.spacing8),
            Text(
              'Complete workouts to see your history',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(
    BuildContext context,
    List<WorkoutHistory> history,
  ) {
    final theme = Theme.of(context);
    final totalSeconds = history.fold<int>(
      0,
      (sum, item) => sum + item.duration,
    );
    final weekStart = DateTime.now().subtract(
      Duration(days: DateTime.now().weekday - 1),
    );
    final weeklyWorkouts = history
        .where(
          (item) => item.completedAt.isAfter(
            DateTime(weekStart.year, weekStart.month, weekStart.day),
          ),
        )
        .length;

    return Card(
      color: theme.colorScheme.primaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rekap Statistik Latihan',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppTheme.spacing12),
            Wrap(
              alignment: WrapAlignment.spaceAround,
              runAlignment: WrapAlignment.center,
              spacing: AppTheme.spacing24,
              runSpacing: AppTheme.spacing16,
              children: [
                _buildStatItem(
                  context,
                  'Total Sesi',
                  '${history.length}',
                  Icons.fitness_center,
                ),
                _buildStatItem(
                  context,
                  'Minggu Ini',
                  '$weeklyWorkouts',
                  Icons.calendar_today,
                ),
                _buildStatItem(
                  context,
                  'Total Waktu',
                  '${totalSeconds ~/ 60}m',
                  Icons.timer,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 88,
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.onPrimaryContainer, size: 24),
          const SizedBox(height: AppTheme.spacing4),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _exportHistory(BuildContext context) async {
    try {
      final encoded = await const BackupService().exportJson();
      await SharePlus.instance.share(
        ShareParams(text: encoded, subject: 'Warrieck history backup'),
      );
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export gagal: $error')));
      }
    }
  }

  Future<void> _showClearHistoryDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus Semua Riwayat',
      message:
          'Apakah Anda yakin ingin menghapus semua riwayat workout? Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Hapus Semua',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    ref.read(workoutHistoryProvider.notifier).clearAllHistory();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Semua riwayat workout telah dihapus')),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    WidgetRef ref,
    WorkoutHistory entry,
    AsyncValue<List<dynamic>> workoutsAsyncValue,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacing8),
      child: ListTile(
        contentPadding: const EdgeInsets.all(AppTheme.spacing16),
        title: workoutsAsyncValue.when(
          loading: () => const Text('Loading...'),
          error: (_, __) => const Text('Error loading workout'),
          data: (workouts) {
            final workout = workouts.firstWhere(
              (w) => w.id == entry.workoutId,
              orElse: () => Workout(
                id: entry.workoutId,
                name: 'Unknown Workout',
                description: 'Workout not found',
                type: WorkoutType.amrap,
                exercises: [],
                duration: 0,
              ),
            );
            return Text(
              entry.workoutName ??
                  entry.workoutSnapshot['name']?.toString() ??
                  workout.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            );
          },
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: AppTheme.spacing8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Completed: ${DateFormat('MMM d, y • h:mm a').format(entry.completedAt)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppTheme.spacing4),
              Text(
                'Duration: ${entry.duration ~/ 60}m ${entry.duration % 60}s',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                'Status: ${entry.status.name}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (entry.totalRounds > 0)
                Text(
                  'Rounds: ${entry.totalRounds}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        trailing: IconButton(
          tooltip: 'Delete history entry',
          icon: const Icon(Icons.delete),
          color: colorScheme.error,
          onPressed: () async {
            final confirmed = await showConfirmDialog(
              context,
              title: 'Delete History',
              message: 'Are you sure you want to delete this workout history?',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (confirmed && context.mounted) {
              await ref
                  .read(workoutHistoryProvider.notifier)
                  .deleteHistoryEntry(entry.id);
            }
          },
        ),
      ),
    );
  }
}
