import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../services/workout_statistics_service.dart';

import '../constants/constants.dart';
import '../models/workout.dart';
import '../models/workout_history.dart';
import '../providers/workout_history_provider.dart';
import '../providers/workout_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_shell.dart';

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

  String _formatClock(int seconds) {
    final total = seconds < 0 ? 0 : seconds;
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$secs';
  }

  String _statusLabel(WorkoutHistoryStatus status) {
    return switch (status) {
      WorkoutHistoryStatus.completed => 'Selesai',
      WorkoutHistoryStatus.finishedEarly => 'Dihentikan Lebih Awal',
      WorkoutHistoryStatus.abandoned => 'Ditinggalkan',
    };
  }

  IconData _typeIcon(String? type, WorkoutType fallback) {
    final normalized = (type ?? '').toLowerCase();
    if (normalized.contains('tabata')) return Icons.fitness_center_outlined;
    if (normalized.contains('emom')) return Icons.update_outlined;
    if (normalized.contains('fortime') || normalized.contains('for_time')) {
      return Icons.speed_outlined;
    }
    if (normalized.contains('amrap')) return Icons.timer_outlined;
    return switch (fallback) {
      WorkoutType.tabata => Icons.fitness_center_outlined,
      WorkoutType.emom => Icons.update_outlined,
      WorkoutType.forTime => Icons.speed_outlined,
      WorkoutType.amrap => Icons.timer_outlined,
    };
  }

  Color _typeAccent(BuildContext context, String? type, WorkoutType fallback) {
    final colors = context.workoutColors;
    final normalized = (type ?? '').toLowerCase();
    if (normalized.contains('tabata')) return colors.tabata;
    if (normalized.contains('emom')) return colors.emom;
    if (normalized.contains('fortime') || normalized.contains('for_time')) {
      return colors.forTime;
    }
    if (normalized.contains('amrap')) return colors.amrap;
    return colors.colorFor(switch (fallback) {
      WorkoutType.amrap => 'amrap',
      WorkoutType.forTime => 'forTime',
      WorkoutType.tabata => 'tabata',
      WorkoutType.emom => 'emom',
    });
  }

  String _buildHistoryCsv(List<WorkoutHistory> entries) {
    String escape(String value) => '"${value.replaceAll('"', '""')}"';
    final header = [
      'id',
      'workoutId',
      'workoutName',
      'workoutType',
      'completedAt',
      'durationSeconds',
      'totalRounds',
      'status',
      'notes',
    ].join(',');
    final rows = entries.map((entry) {
      return [
        escape(entry.id),
        escape(entry.workoutId),
        escape(entry.workoutName ?? ''),
        escape(entry.workoutType ?? ''),
        escape(entry.completedAt.toIso8601String()),
        entry.duration.toString(),
        entry.totalRounds.toString(),
        entry.status.name,
        escape(entry.notes),
      ].join(',');
    });
    return [header, ...rows].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final historyAsyncValue = ref.watch(workoutHistoryProvider);
    final workoutsAsyncValue = ref.watch(workoutProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final headerActions = historyAsyncValue.maybeWhen(
      data: (history) {
        if (history.isEmpty) return const <Widget>[];
        return [
          OutlinedButton.icon(
            onPressed: () => _exportHistory(context, history),
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('Export Log'),
          ),
          const SizedBox(width: AppTheme.spacing8),
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            color: colorScheme.error,
            tooltip: 'Hapus semua riwayat',
            onPressed: () => _showClearHistoryDialog(context, ref),
          ),
        ];
      },
      orElse: () => const <Widget>[],
    );

    return NeoScaffold(
      title: 'Workout History',
      subtitle:
          'Look back at completed intervals, durations, and training streaks.',
      actions: [
        ...headerActions,
        const SizedBox(width: AppTheme.spacing8),
      ],
      body: historyAsyncValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: AppTheme.spacing8),
              Text('Gagal memuat riwayat: $err', textAlign: TextAlign.center),
              const SizedBox(height: AppTheme.spacing8),
              FilledButton.icon(
                onPressed: () =>
                    ref.read(workoutHistoryProvider.notifier).loadHistory(),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
        data: (history) {
          if (history.isEmpty) {
            return _buildEmptyState(context);
          }
          final filteredHistory = WorkoutStatisticsService.filter(
            history,
            query: _searchController.text,
            status: _status,
          );
          return AppPageShell(
            maxWidth: AppTheme.pageMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatsRow(context, history),
                const SizedBox(height: AppTheme.sectionGap),
                _buildSearchAndFilters(context),
                const SizedBox(height: AppTheme.spacing16),
                if (filteredHistory.isEmpty)
                  _buildNoMatch(context)
                else
                  _buildHistoryPanel(
                    context,
                    filteredHistory,
                    workoutsAsyncValue,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, List<WorkoutHistory> history) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statistics = WorkoutStatisticsService.calculate(history);
    final now = DateTime.now();
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final weeklyWorkouts = history
        .where(
          (item) =>
              item.status != WorkoutHistoryStatus.abandoned &&
              !item.completedAt.isBefore(weekStart),
        )
        .length;

    final tiles = <Widget>[
      _statTile(
        context,
        label: 'TOTAL SESSIONS',
        value: '${statistics.sessionCount}',
        valueColor: scheme.onSurface,
      ),
      _statTile(
        context,
        label: 'COMPLETED',
        value: '${statistics.completedSessionCount}',
        valueColor: scheme.primary,
      ),
      _statTile(
        context,
        label: 'THIS WEEK',
        value: '$weeklyWorkouts',
        valueColor: scheme.secondary,
      ),
      _statTile(
        context,
        label: 'TOTAL TIME',
        value: _formatDuration(statistics.activeTimeSeconds),
        valueColor: scheme.onSurface,
      ),
      _statTile(
        context,
        label: 'STREAK',
        value: '${statistics.currentStreakDays} days',
        valueColor: scheme.onPrimaryContainer,
        fill: scheme.primaryContainer,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1020
            ? 5
            : (constraints.maxWidth >= 700 ? 3 : 2);
        final rows = <Widget>[];
        for (var i = 0; i < tiles.length; i += cols) {
          final slice = tiles.sublist(i, (i + cols).clamp(0, tiles.length));
          rows.add(
            Row(
              children: [
                for (var j = 0; j < slice.length; j++) ...[
                  Expanded(child: slice[j]),
                  if (j < slice.length - 1)
                    const SizedBox(width: AppTheme.spacing16),
                ],
              ],
            ),
          );
          if (i + cols < tiles.length) {
            rows.add(const SizedBox(height: AppTheme.spacing16));
          }
        }
        return Column(children: rows);
      },
    );
  }

  Widget _statTile(
    BuildContext context, {
    required String label,
    required String value,
    required Color valueColor,
    Color? fill,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacing20),
      decoration: BoxDecoration(
        color: fill ?? scheme.surfaceContainer,
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppTheme.spacing8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters(BuildContext context) {
    final search = SizedBox(
      width: 288,
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search by workout or mode...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    final chips = Wrap(
      alignment: WrapAlignment.end,
      spacing: AppTheme.spacing8,
      runSpacing: AppTheme.spacing8,
      children: [
        for (final entry in const [
          (HistoryStatusFilter.all, 'All Statuses'),
          (HistoryStatusFilter.completed, 'Completed'),
          (HistoryStatusFilter.finishedEarly, 'Stopped Early'),
          (HistoryStatusFilter.abandoned, 'Abandoned'),
        ])
          ChoiceChip(
            label: Text(entry.$2),
            selected: _status == entry.$1,
            onSelected: (_) => setState(() => _status = entry.$1),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 700) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: double.infinity, child: search),
              const SizedBox(height: AppTheme.spacing12),
              chips,
            ],
          );
        }
        return Row(
          children: [
            search,
            const Spacer(),
            Expanded(child: chips),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return AppPageShell(
      scrollable: false,
      maxWidth: AppTheme.pageMaxWidth,
      child: Center(
        child: NeoPanel(
          padding: const EdgeInsets.all(AppTheme.spacing32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_outlined,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppTheme.spacing16),
              Text(
                'No workout history yet',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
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
      ),
    );
  }

  Widget _buildNoMatch(BuildContext context) {
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        children: [
          const Text('No matching history entries'),
          const SizedBox(height: AppTheme.spacing8),
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() => _status = HistoryStatusFilter.all);
            },
            child: const Text('Tampilkan semua riwayat'),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryPanel(
    BuildContext context,
    List<WorkoutHistory> entries,
    AsyncValue<List<dynamic>> workoutsAsyncValue,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            _buildHistoryRow(context, entries[i], workoutsAsyncValue),
            if (i < entries.length - 1)
              Divider(color: scheme.outlineVariant, height: 1),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryRow(
    BuildContext context,
    WorkoutHistory entry,
    AsyncValue<List<dynamic>> workoutsAsyncValue,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final workout = workoutsAsyncValue.maybeWhen(
      data: (workouts) => workouts.firstWhere(
        (w) => w.id == entry.workoutId,
        orElse: () => Workout(
          id: entry.workoutId,
          name: 'Unknown Workout',
          description: 'Workout not found',
          type: WorkoutType.amrap,
          exercises: [],
          duration: 0,
        ),
      ),
      orElse: () => null,
    );
    final title =
        entry.workoutName ??
        entry.workoutSnapshot['name']?.toString() ??
        workout?.name ??
        'Unknown Workout';
    final typeTag = (entry.workoutType ?? workout?.type.name ?? '')
        .toUpperCase();
    final accent = _typeAccent(
      context,
      entry.workoutType,
      workout?.type ?? WorkoutType.amrap,
    );
    final completed = entry.status == WorkoutHistoryStatus.completed;
    final statusColor = completed ? scheme.primary : scheme.error;
    final statusText = completed
        ? 'COMPLETED'
        : (entry.status == WorkoutHistoryStatus.finishedEarly
              ? 'STOPPED EARLY'
              : _statusLabel(entry.status).toUpperCase());

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacing24,
        vertical: AppTheme.spacing16,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border.all(
                color: scheme.outlineVariant,
                width: AppTheme.borderWidth,
              ),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Icon(
              _typeIcon(entry.workoutType, workout?.type ?? WorkoutType.amrap),
              size: 18,
              color: accent,
            ),
          ),
          const SizedBox(width: AppTheme.spacing16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (typeTag.isNotEmpty) ...[
                      const SizedBox(width: AppTheme.spacing8),
                      Flexible(
                        child: Text(
                          typeTag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppTheme.spacing4),
                Text(
                  DateFormat(
                    'MMM d, y • h:mm a',
                  ).format(entry.completedAt.toLocal()),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (entry.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: AppTheme.spacing4),
                  Text(
                    entry.notes.trim(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (entry.totalRounds > 0) ...[
                  const SizedBox(height: AppTheme.spacing4),
                  Text(
                    '${entry.totalRounds} rounds • ${_statusLabel(entry.status)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppTheme.spacing16),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatClock(entry.duration),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: AppTheme.spacing4),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.spacing8),
          IconButton(
            tooltip: 'Delete history entry',
            icon: const Icon(Icons.delete_outline),
            color: scheme.onSurfaceVariant,
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Delete History',
                message:
                    'Are you sure you want to delete this workout history?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!confirmed || !context.mounted) return;
              try {
                await ref
                    .read(workoutHistoryProvider.notifier)
                    .deleteHistoryEntry(entry.id);
              } on Object catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Gagal menghapus riwayat: $error')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _exportHistory(
    BuildContext context,
    List<WorkoutHistory> entries,
  ) async {
    try {
      final csv = _buildHistoryCsv(entries);
      await SharePlus.instance.share(
        ShareParams(text: csv, subject: 'Warrieck history'),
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

    try {
      await ref.read(workoutHistoryProvider.notifier).clearAllHistory();
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus riwayat: $error')),
      );
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Semua riwayat workout telah dihapus')),
    );
  }
}
