import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../widgets/app_markdown.dart';
import '../widgets/confirm_dialog.dart';
import '../models/workout.dart';
import '../services/workout_filter.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_retention_provider.dart';
import 'dart:async';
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

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= AppTheme.breakpointExpanded;
    final isTablet = screenWidth > 600 && screenWidth <= 1200;
    final crossAxisCount = isDesktop ? 4 : (isTablet ? 3 : 2);
    final padding = isDesktop ? 32.0 : (isTablet ? 24.0 : 16.0);

    final workoutsAsyncValue = ref.watch(workoutProvider);
    final retention = ref.watch(workoutRetentionProvider);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'Warrieck logo',
              image: true,
              child: Image.asset(
                'assets/images/warrieckTimerLogo.png',
                width: isDesktop ? 40 : 36,
                height: isDesktop ? 40 : 36,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: AppTheme.spacing8),
            Text(
              'Warrieck',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: isDesktop ? 28 : (isTablet ? 24 : 20),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        backgroundColor: colorScheme.surface,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        actions: [
          IconButton(
            tooltip: 'Workout history',
            icon: const Icon(Icons.history),
            onPressed: () {
              context.push('/history');
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () {
              context.push('/settings');
            },
          ),
        ],
      ),
      body: AppPageShell(
        maxWidth: AppTheme.pageMaxWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Motivational Text
            Center(
              child: Card(
                color: colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spacing24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment
                        .center, // Center content within the column
                    children: [
                      Text(
                        _motivationalQuotes[_currentQuoteIndex]['quote']!,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontSize: isDesktop ? 20 : (isTablet ? 18 : 16),
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        textAlign: TextAlign.center, // Ensure text is centered
                      ),
                      if (_motivationalQuotes[_currentQuoteIndex]['author'] !=
                          null)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppTheme.spacing8,
                          ), // Space above author
                          child: Text(
                            '- ${_motivationalQuotes[_currentQuoteIndex]['author']!}',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  fontSize: isDesktop
                                      ? 14
                                      : (isTablet ? 12 : 10),
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                  fontStyle: FontStyle.italic,
                                ),
                            textAlign:
                                TextAlign.center, // Ensure text is centered
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: padding / 2,
            ), // Add some space below motivational text
            Text(
              'Workout Types',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppTheme.spacing4),
            Text(
              'Choose a format and start training',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: isDesktop ? 14 : 12,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
            SizedBox(height: padding),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: padding,
              crossAxisSpacing: padding,
              childAspectRatio: isDesktop ? 1.2 : (isTablet ? 1.1 : 1.0),
              children: [
                _buildWorkoutTypeCard(
                  context,
                  'AMRAP',
                  'As Many Rounds/Reps As Possible',
                  Icons.timer,
                  context.workoutColors.amrap,
                  isDesktop,
                  isTablet,
                  WorkoutType.amrap,
                ),
                _buildWorkoutTypeCard(
                  context,
                  'FOR TIME',
                  'Complete Workout as Fast as Possible',
                  Icons.speed,
                  context.workoutColors.forTime,
                  isDesktop,
                  isTablet,
                  WorkoutType.forTime,
                ),
                _buildWorkoutTypeCard(
                  context,
                  'TABATA',
                  '20s Work, 10s Rest',
                  Icons.fitness_center,
                  context.workoutColors.tabata,
                  isDesktop,
                  isTablet,
                  WorkoutType.tabata,
                ),
                _buildWorkoutTypeCard(
                  context,
                  'EMOM',
                  'Every Minute On the Minute',
                  Icons.update,
                  context.workoutColors.emom,
                  isDesktop,
                  isTablet,
                  WorkoutType.emom,
                ),
              ],
            ),
            SizedBox(height: padding * 1.5),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppTheme.spacing12,
              runSpacing: AppTheme.spacing8,
              children: [
                Text(
                  'My Workout Routines',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontSize: isDesktop ? 24 : (isTablet ? 20 : 18),
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => context.push('/add-workout'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search workouts',
                hintText: 'Name, description, category, or timer type',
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
            const SizedBox(height: AppTheme.spacing8),
            Wrap(
              spacing: AppTheme.spacing8,
              children: [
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
            ),
            SizedBox(height: padding),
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
                  return Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.fitness_center,
                          size: 64,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No workout routines yet',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 16,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to create your first workout',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 14,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                        ),
                      ],
                    ),
                  );
                }
                if (filteredWorkouts.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppTheme.spacing24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 48,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: AppTheme.spacing8),
                          Text(
                            'No matching workouts',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppTheme.spacing8),
                          Text(
                            'Try another search or show all workouts.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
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
                    ),
                  );
                }
                return Column(
                  children: [
                    _buildWorkoutSectionTitle(context, switch (_workoutFilter) {
                      WorkoutListFilter.all => 'All workouts',
                      WorkoutListFilter.favorites => 'Favorites',
                      WorkoutListFilter.recent => 'Recent workouts',
                    }),
                    ...filteredWorkouts.map(
                      (workout) => _buildWorkoutCard(
                        context,
                        ref,
                        workout,
                        padding,
                        isFavorite: retention.favoriteIds.contains(workout.id),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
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

  Widget _buildWorkoutTypeCard(
    BuildContext context,
    String title,
    String description,
    IconData icon,
    Color color,
    bool isDesktop,
    bool isTablet,
    WorkoutType type,
  ) {
    bool isHovered = false;
    return StatefulBuilder(
      builder: (context, setState) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final cardRadius = BorderRadius.circular(AppTheme.radiusMedium);
        final cardColor = colorScheme.surfaceContainerLowest;

        void openSetup() {
          switch (type) {
            case WorkoutType.amrap:
              context.push('/amrap-setup');
              break;
            case WorkoutType.forTime:
              context.push('/for-time-setup');
              break;
            case WorkoutType.tabata:
              context.push('/tabata-setup');
              break;
            case WorkoutType.emom:
              context.push('/emom-setup');
              break;
          }
        }

        return MouseRegion(
          onEnter: (_) => setState(() => isHovered = true),
          onExit: (_) => setState(() => isHovered = false),
          child: Card(
            color: cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: cardRadius,
              side: BorderSide(
                color: isHovered
                    ? colorScheme.onSurface
                    : colorScheme.outlineVariant,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: openSetup,
              borderRadius: cardRadius,
              child: Padding(
                padding: EdgeInsets.all(
                  isDesktop ? AppTheme.spacing20 : AppTheme.spacing16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Paper tile: hairline square, ink glyph, and the
                        // format hue demoted to a 3px tick under the tile.
                        Column(
                          children: [
                            Container(
                              width: isDesktop ? 56 : 40,
                              height: isDesktop ? 56 : 40,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: colorScheme.outlineVariant,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusMedium,
                                ),
                              ),
                              child: Icon(
                                icon,
                                size: isDesktop ? 28 : 22,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacing4),
                            Container(
                              width: isDesktop ? 56 : 40,
                              height: 3,
                              color: color,
                            ),
                          ],
                        ),
                        Icon(
                          Icons.arrow_outward,
                          size: 20,
                          color: isHovered
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Row(
                      children: [
                        Icon(
                          Icons.play_arrow,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        const SizedBox(width: AppTheme.spacing4),
                        Text(
                          'START SESSION',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWorkoutSectionTitle(BuildContext context, String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppTheme.spacing8),
        child: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildWorkoutCard(
    BuildContext context,
    WidgetRef ref,
    Workout workout,
    double padding, {
    required bool isFavorite,
  }) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      margin: EdgeInsets.only(bottom: padding),
      child: InkWell(
        onTap: () {
          ref.read(workoutRetentionProvider.notifier).recordRecent(workout.id);
          context.push('/workout-detail/${workout.id}');
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Tampilkan icon dengan warna yang dipilih
              Material(
                color: Color(workout.colorValue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                ),
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: Icon(
                    _getIconData(workout.iconName),
                    color: AppThemeData.onColor(Color(workout.colorValue)),
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppTheme.spacing8,
                      runSpacing: AppTheme.spacing4,
                      children: [
                        Text(
                          workout.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 16,
                              ),
                        ),
                        // Tampilkan category sebagai chip dengan warna yang dipilih pengguna
                        Chip(
                          label: Text(
                            workout.category.toString().split('.').last,
                          ),
                          backgroundColor: Color(workout.colorValue),
                          labelStyle: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: AppThemeData.onColor(
                                  Color(workout.colorValue),
                                ),
                              ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Container(
                      constraints: BoxConstraints(maxHeight: 60),
                      child: MarkdownBody(
                        data: workout.description,
                        styleSheet: appMarkdownStyleSheet(context),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Start workout',
                    icon: const Icon(Icons.play_arrow),
                    onPressed: () => _startWorkout(workout),
                  ),
                  IconButton(
                    tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    onPressed: () => ref
                        .read(workoutRetentionProvider.notifier)
                        .toggleFavorite(workout.id),
                  ),
                  IconButton(
                    tooltip: 'Duplicate workout',
                    icon: const Icon(Icons.copy),
                    onPressed: () async {
                      try {
                        await ref
                            .read(workoutProvider.notifier)
                            .duplicateWorkout(workout.id);
                        if (!context.mounted) return;
                        setState(() => _workoutFilter = WorkoutListFilter.all);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('"${workout.name}" diduplikasi'),
                          ),
                        );
                      } on Object catch (error) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal menduplikasi: $error')),
                        );
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Edit workout',
                    icon: const Icon(Icons.edit),
                    onPressed: () => _editWorkout(context, workout),
                  ),
                  IconButton(
                    tooltip: 'Delete workout',
                    icon: const Icon(Icons.delete),
                    onPressed: () async {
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
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper method untuk mendapatkan IconData dari string nama icon
  IconData _getIconData(String iconName) {
    // Default icon jika iconName kosong atau tidak ditemukan
    if (iconName.isEmpty) {
      return Icons.fitness_center;
    }

    // Map nama icon ke IconData
    final Map<String, IconData> iconMap = {
      'fitness_center': Icons.fitness_center,
      'directions_run': Icons.directions_run,
      'directions_bike': Icons.directions_bike,
      'pool': Icons.pool,
      'sports_gymnastics': Icons.sports_gymnastics,
      'sports_basketball': Icons.sports_basketball,
      'sports_football': Icons.sports_football,
      'sports_soccer': Icons.sports_soccer,
      'sports_volleyball': Icons.sports_volleyball,
      'sports_tennis': Icons.sports_tennis,
      'sports_martial_arts': Icons.sports_martial_arts,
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
