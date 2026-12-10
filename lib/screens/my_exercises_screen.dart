import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../widgets/app_markdown.dart';
import '../widgets/confirm_dialog.dart';
import '../models/workout.dart';
import '../services/workout_filter.dart';
import '../services/workout_statistics_service.dart';
import '../providers/workout_history_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_retention_provider.dart';
import '../constants/constants.dart';
import '../screens/add_workout_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_shell.dart';

class MyExercisesScreen extends ConsumerStatefulWidget {
  const MyExercisesScreen({super.key});

  @override
  ConsumerState<MyExercisesScreen> createState() => _MyExercisesScreenState();
}

class _MyExercisesScreenState extends ConsumerState<MyExercisesScreen> {
  // List of motivational quotes with authors
  final List<Map<String, String>> _motivationalQuotes = [
    {
      'quote': "The body achieves what the mind believes.",
      'author': 'Napoleon Hill',
    },
    {'quote': 'Sweat is your fat crying.', 'author': 'Unknown'},
    {'quote': "Today's actions are tomorrow's results.", 'author': 'Unknown'},
    {
      'quote': "When you feel like stopping, think about why you started.",
      'author': 'Unknown',
    },
    {'quote': 'Train hard, turn heads.', 'author': 'Unknown'},
    {
      'quote': "The only bad workout is the one that didn't happen.",
      'author': 'Unknown',
    },
    {
      'quote':
          "Your body can stand almost anything. It's your mind that you have to convince.",
      'author': 'Unknown',
    },
    {
      'quote': 'Push yourself because no one else is going to do it for you.',
      'author': 'Unknown',
    },
    {'quote': 'The only limit is you.', 'author': 'Unknown'},
    {'quote': 'Strive for progress, not perfection.', 'author': 'Unknown'},
    {
      'quote': 'Believe you can, and you\'re halfway there.',
      'author': 'Theodore Roosevelt',
    },
    {
      'quote':
          'The pain you feel today, will be the strength you feel tomorrow.',
      'author': 'Unknown',
    },
    {'quote': 'Make sweat your best accessory.', 'author': 'Unknown'},
  ];
  final TextEditingController _searchController = TextEditingController();
  String _workoutQuery = '';
  WorkoutListFilter _workoutFilter = WorkoutListFilter.all;

  int _currentQuoteIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Start the timer to change text every few seconds
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      setState(() {
        _currentQuoteIndex =
            (_currentQuoteIndex + 1) % _motivationalQuotes.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel(); // Cancel the timer to prevent memory leaks
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _workoutQuery = '');
  }

  void _startWorkout(Workout workout) {
    ref.read(workoutRetentionProvider.notifier).recordRecent(workout.id);
    final typeParam = switch (workout.type) {
      WorkoutType.amrap => 'amrap',
      WorkoutType.forTime => 'fortime',
      WorkoutType.tabata => 'tabata',
      WorkoutType.emom => 'emom',
    };
    context.push('/workout-timer?id=${workout.id}&type=$typeParam');
  }

  void _editWorkout(BuildContext context, Workout workout) {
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
    final retention = ref.watch(workoutRetentionProvider);
    final history = ref.watch(workoutHistoryProvider);
    final stats = history.maybeWhen(
      data: (entries) => WorkoutStatisticsService.calculate(entries),
      orElse: () => null,
    );
    final quote = _motivationalQuotes[_currentQuoteIndex];

    return NeoScaffold(
      title: 'Training Hub',
      subtitle: 'Choose a timer format or launch one of your saved routines.',
      actions: [
        NeoPrimaryButton(
          onPressed: () => context.push('/add-workout'),
          icon: Icons.add,
          label: 'New Routine',
        ),
        const SizedBox(width: AppTheme.spacing8),
      ],
      body: AppPageShell(
        maxWidth: AppTheme.pageMaxWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final dailyFocus = _buildDailyFocus(context, quote, stats);
                final thisWeek = _buildThisWeek(context, stats);
                if (constraints.maxWidth < 860) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      dailyFocus,
                      const SizedBox(height: AppTheme.spacing16),
                      thisWeek,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: dailyFocus),
                    const SizedBox(width: AppTheme.spacing24),
                    Expanded(child: thisWeek),
                  ],
                );
              },
            ),
            const SizedBox(height: AppTheme.sectionGap),
            _buildWorkoutTypesHeader(context),
            const SizedBox(height: AppTheme.spacing16),
            _buildWorkoutTypesGrid(context),
            const SizedBox(height: AppTheme.sectionGap),
            _buildRoutinesHeader(context),
            const SizedBox(height: AppTheme.spacing16),
            workoutsAsyncValue.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: AppTheme.spacing8),
                    Text(
                      'Gagal memuat workout: $err',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    FilledButton.icon(
                      onPressed: () =>
                          ref.read(workoutProvider.notifier).loadWorkouts(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
              data: (workouts) {
                final filteredWorkouts = filterWorkouts(
                  workouts: workouts,
                  query: _workoutQuery,
                  filter: _workoutFilter,
                  favoriteIds: retention.favoriteIds,
                  recentIds: retention.recentIds,
                );
                if (workouts.isEmpty) {
                  return _buildEmptyLibrary(context);
                }
                if (filteredWorkouts.isEmpty) {
                  return _buildNoMatch(context);
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1020
                        ? 3
                        : (constraints.maxWidth >= 700 ? 2 : 1);
                    // Cells grow taller as the text scale rises so card
                    // content keeps room instead of overflowing the fixed
                    // aspect ratio (ratio 100 baseline = scale 1.0).
                    final scale =
                        MediaQuery.textScalerOf(context).scale(100) / 100;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: AppTheme.spacing16,
                        mainAxisSpacing: AppTheme.spacing16,
                        childAspectRatio:
                            (cols == 1 ? 2.4 : 1.55) / scale.clamp(1, 3),
                      ),
                      itemCount: filteredWorkouts.length,
                      itemBuilder: (context, index) => _buildRoutineCard(
                        context,
                        filteredWorkouts[index],
                        isFavorite: retention.favoriteIds.contains(
                          filteredWorkouts[index].id,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppTheme.spacing8),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyFocus(
    BuildContext context,
    Map<String, String> quote,
    WorkoutStatistics? stats,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final author = quote['author'];
    final quoteText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DAILY FOCUS',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.secondary,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: AppTheme.spacing8),
        Text(
          quote['quote']!,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppTheme.spacing4),
        Text(
          author == null || author == 'Unknown'
              ? 'Jump straight into your next session.'
              : '— $author',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final roundsChip = Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            stats == null ? '00:20' : '00:20',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            '8 ROUNDS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
    return NeoPanel(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // On narrow cards (or at the largest text scales) the rounds
              // chip no longer fits beside the quote; stack it below.
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    quoteText,
                    const SizedBox(height: AppTheme.spacing16),
                    roundsChip,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: quoteText),
                  const SizedBox(width: AppTheme.spacing16),
                  roundsChip,
                ],
              );
            },
          ),
          const SizedBox(height: AppTheme.spacing16),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppTheme.spacing16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'LAST USED: TABATA CLASSIC',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Flexible(
                child: TextButton.icon(
                  onPressed: () => context.push('/tabata-setup'),
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: const Text(
                    'Open Timer Studio',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThisWeek(BuildContext context, WorkoutStatistics? stats) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sessions = stats?.sessionCount ?? 0;
    final minutes = ((stats?.activeTimeSeconds ?? 0) / 60).round();
    return NeoPanel(
      padding: const EdgeInsets.all(26),
      color: scheme.surfaceContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'This Week',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              NeoTag('Active'),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          Row(
            children: [
              Expanded(
                child: _statWell(
                  context,
                  value: '$sessions',
                  label: 'Sessions',
                  valueColor: scheme.onSurface,
                ),
              ),
              const SizedBox(width: AppTheme.spacing16),
              Expanded(
                child: _statWell(
                  context,
                  value: '${minutes}m',
                  label: 'Work time',
                  valueColor: scheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          TextButton.icon(
            onPressed: () => context.push('/history'),
            icon: const Icon(Icons.north_east, size: 16),
            label: const Text('View full log'),
          ),
        ],
      ),
    );
  }

  Widget _statWell(
    BuildContext context, {
    required String value,
    required String label,
    required Color valueColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 19),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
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
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppTheme.spacing4),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkoutTypesHeader(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Workout Types',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Flexible(
          child: Text(
            'Choose a format and start training',
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkoutTypesGrid(BuildContext context) {
    final workouts = context.workoutColors;
    final cards = <Widget>[
      _buildTypeCard(
        context,
        title: 'AMRAP',
        description: 'As many rounds and reps as possible in a fixed window.',
        icon: Icons.timer_outlined,
        accent: workouts.amrap,
        meta: '12:00',
        route: '/amrap-setup',
      ),
      _buildTypeCard(
        context,
        title: 'FOR TIME',
        description: 'Complete the prescribed work as fast as possible.',
        icon: Icons.speed_outlined,
        accent: workouts.forTime,
        meta: 'COUNT UP',
        route: '/for-time-setup',
      ),
      _buildTypeCard(
        context,
        title: 'TABATA',
        description: '20s high-output work alternated with 10s rest.',
        icon: Icons.fitness_center_outlined,
        accent: workouts.tabata,
        meta: '04:00',
        route: '/tabata-setup',
      ),
      _buildTypeCard(
        context,
        title: 'EMOM',
        description: 'Every minute on the minute paced interval blocks.',
        icon: Icons.update_outlined,
        accent: workouts.emom,
        meta: '10:00',
        route: '/emom-setup',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1020
            ? 4
            : (constraints.maxWidth >= 700 ? 2 : 1);
        if (cols == 1) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                cards[i],
                if (i < cards.length - 1)
                  const SizedBox(height: AppTheme.spacing16),
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i < cards.length - 1)
                const SizedBox(width: AppTheme.spacing16),
            ],
          ],
        );
      },
    );
  }

  Widget _buildTypeCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required Color accent,
    required String meta,
    required String route,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: NeoPanel(
        padding: const EdgeInsets.all(26),
        child: InkWell(
          onTap: () => context.push(route),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                    child: Icon(icon, size: 16, color: accent),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_outward,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spacing16),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTheme.spacing8),
              Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppTheme.spacing16),
              Divider(color: scheme.outlineVariant, height: 1),
              const SizedBox(height: AppTheme.spacing12),
              Row(
                children: [
                  Text(
                    'START SESSION',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoutinesHeader(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760;
        final titleAndChips = Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppTheme.spacing8,
          runSpacing: AppTheme.spacing8,
          children: [
            Text(
              'My Workout Routines',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            for (final filter in WorkoutListFilter.values)
              ChoiceChip(
                label: Text(switch (filter) {
                  WorkoutListFilter.all => 'All',
                  WorkoutListFilter.favorites => 'Favorites',
                  WorkoutListFilter.recent => 'Recent',
                }),
                selected: _workoutFilter == filter,
                onSelected: (_) => setState(() => _workoutFilter = filter),
              ),
          ],
        );
        final search = SizedBox(
          width: narrow ? double.infinity : 288,
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search saved routines...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _workoutQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: _clearSearch,
                    ),
            ),
            onChanged: (value) => setState(() => _workoutQuery = value),
          ),
        );
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleAndChips,
              const SizedBox(height: AppTheme.spacing12),
              search,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: titleAndChips),
            const SizedBox(width: AppTheme.spacing16),
            search,
          ],
        );
      },
    );
  }

  Widget _buildEmptyLibrary(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing32),
      child: Column(
        children: [
          Icon(
            Icons.fitness_center_outlined,
            size: 48,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppTheme.spacing16),
          Text(
            'No workout routines yet',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spacing8),
          Text(
            'Tap + to create your first workout',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTheme.spacing16),
          NeoPrimaryButton(
            onPressed: () => context.push('/add-workout'),
            icon: Icons.add,
            label: 'New Routine',
          ),
        ],
      ),
    );
  }

  Widget _buildNoMatch(BuildContext context) {
    final theme = Theme.of(context);
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppTheme.spacing8),
          Text(
            'No matching workouts',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spacing8),
          Text(
            'Try another search or show all workouts.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppTheme.spacing8),
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() {
                _workoutQuery = '';
                _workoutFilter = WorkoutListFilter.all;
              });
            },
            child: const Text('Show all workouts'),
          ),
        ],
      ),
    );
  }

  Widget _buildRoutineCard(
    BuildContext context,
    Workout workout, {
    required bool isFavorite,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final userColor = Color(workout.colorValue);
    final category = workout.category.toString().split('.').last;
    final duration = _formatDuration(workout);
    final typeLabel = switch (workout.type) {
      WorkoutType.amrap => 'AMRAP',
      WorkoutType.forTime => 'FOR TIME',
      WorkoutType.tabata => 'TABATA',
      WorkoutType.emom => 'EMOM',
    };

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: NeoPanel(
        padding: const EdgeInsets.all(26),
        child: InkWell(
          onTap: () {
            ref
                .read(workoutRetentionProvider.notifier)
                .recordRecent(workout.id);
            context.push('/workout-detail/${workout.id}');
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$typeLabel • ${category.toUpperCase()}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: userColor,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    duration,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spacing8),
              Text(
                workout.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppTheme.spacing8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 42),
                child: workout.description.trim().isEmpty
                    ? Text(
                        'No description',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : MarkdownBody(
                        data: workout.description,
                        styleSheet: appMarkdownStyleSheet(context),
                      ),
              ),
              const Spacer(),
              Divider(color: scheme.outlineVariant, height: 1),
              const SizedBox(height: AppTheme.spacing12),
              Row(
                children: [
                  Icon(
                    _getIconData(workout.iconName),
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppTheme.spacing8),
                  Expanded(
                    child: Text(
                      '${workout.exercises.length} exercises',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                    icon: Icon(
                      size: 18,
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? scheme.error : null,
                    ),
                    onPressed: () => ref
                        .read(workoutRetentionProvider.notifier)
                        .toggleFavorite(workout.id),
                  ),
                  TextButton.icon(
                    onPressed: () => _startWorkout(workout),
                    icon: const Icon(Icons.play_arrow, size: 16),
                    label: const Text('Run'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More actions',
                    icon: const Icon(Icons.more_horiz),
                    onSelected: (value) async {
                      if (value == 'edit') {
                        _editWorkout(context, workout);
                      } else if (value == 'duplicate') {
                        try {
                          await ref
                              .read(workoutProvider.notifier)
                              .duplicateWorkout(workout.id);
                          if (!context.mounted) return;
                          setState(
                            () => _workoutFilter = WorkoutListFilter.all,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('"${workout.name}" diduplikasi'),
                            ),
                          );
                        } on Object catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal menduplikasi: $error'),
                            ),
                          );
                        }
                      } else if (value == 'delete') {
                        final confirmed = await showConfirmDialog(
                          context,
                          title: 'Confirm Delete',
                          message:
                              'Are you sure you want to delete "${workout.name}"?',
                          confirmLabel: 'Delete',
                          destructive: true,
                        );
                        if (!confirmed || !context.mounted) return;
                        try {
                          await ref
                              .read(workoutProvider.notifier)
                              .deleteWorkout(workout.id);
                        } on Object catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Gagal menghapus: $error')),
                          );
                        }
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.edit),
                          title: Text('Edit workout'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'duplicate',
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.copy),
                          title: Text('Duplicate workout'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.delete),
                          title: Text('Delete workout'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Workout workout) {
    final total = switch (workout.type) {
      WorkoutType.tabata =>
        workout.rounds * (workout.workTime + workout.restTime) +
            workout.exercises.length * workout.transitionTime,
      WorkoutType.emom => workout.rounds * workout.intervalTime,
      WorkoutType.amrap || WorkoutType.forTime => workout.duration,
    };
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  // Helper method untuk mendapatkan IconData dari string nama icon
  IconData _getIconData(String iconName) {
    if (iconName.isEmpty) return Icons.fitness_center;

    final Map<String, IconData> iconMap = {
      'fitness_center': Icons.fitness_center,
      'directions_run': Icons.directions_run,
      'directions_bike': Icons.directions_bike,
      'pool': Icons.pool,
      'sports_gymnastics': Icons.sports_gymnastics,
      'sports_martial_arts': Icons.sports_martial_arts,
      'sports_basketball': Icons.sports_basketball,
      'sports_football': Icons.sports_football,
      'sports_math': Icons.sports_martial_arts,
      'sports_soccer': Icons.sports_soccer,
      'sports_volleyball': Icons.sports_volleyball,
      'sports_tennis': Icons.sports_tennis,
      'sports_kabaddi': Icons.sports_kabaddi,
      'sports_handball': Icons.sports_handball,
      'sports_cricket': Icons.sports_cricket,
      'sports_baseball': Icons.sports_baseball,
      'sports_esports': Icons.sports_esports,
      'hiking': Icons.hiking,
      'rowing': Icons.rowing,
      'local_fire_department': Icons.local_fire_department,
      'timer': Icons.timer,
      'speed': Icons.speed,
      'update': Icons.update,
    };

    return iconMap[iconName] ?? Icons.fitness_center;
  }
}
