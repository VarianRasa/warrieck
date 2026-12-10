import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/constants.dart';
import '../main.dart' show wakelockService;
import '../models/workout.dart';
import '../models/workout_history.dart';
import '../providers/workout_history_provider.dart';
import '../providers/workout_provider.dart';
import '../services/timer_cue_service.dart';
import '../theme/app_theme.dart';
import '../timer/timer_engine.dart';
import '../timer/timer_session_controller.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/timer_controls.dart';
import '../widgets/timer_display.dart';

class WorkoutTimerScreen extends ConsumerStatefulWidget {
  final String? workoutId;
  final int? initialDuration;
  final String? type;
  final DateTime Function()? timerNow;

  const WorkoutTimerScreen({
    super.key,
    this.workoutId,
    this.initialDuration,
    this.type,
    this.timerNow,
  });

  @override
  ConsumerState<WorkoutTimerScreen> createState() => _WorkoutTimerScreenState();
}

class _WorkoutTimerScreenState extends ConsumerState<WorkoutTimerScreen>
    with WidgetsBindingObserver {
  DateTime _now() => widget.timerNow?.call() ?? DateTime.now();
  AudioPlayer? _audioPlayer;
  TimerSessionController? _controller;
  WorkoutType? _workoutType;
  Workout? _selectedWorkout;
  DateTime? _startedAt;
  bool _terminalHandled = false;
  SharedPreferencesTimerStateStore? _timerStore;
  bool _restoreAttempted = false;

  TimerState get _timerState => _controller?.state ?? TimerState.ready();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeWorkoutType();
    _initializeWorkout();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _timerStore = null;
    _audioPlayer?.dispose();
    unawaited(wakelockService.disableAfterSession());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller?.onAppResumed() ?? Future<void>.value());
    }
  }

  void _initializeWorkoutType() {
    _workoutType = switch (widget.type) {
      'amrap' => WorkoutType.amrap,
      'fortime' || 'for_time' => WorkoutType.forTime,
      'tabata' => WorkoutType.tabata,
      'emom' => WorkoutType.emom,
      _ => null,
    };
  }

  void _initializeWorkout() {
    final workoutsAsyncValue = ref.read(workoutProvider);
    if (workoutsAsyncValue is! AsyncData || workoutsAsyncValue.value == null) {
      return;
    }
    _selectWorkout(workoutsAsyncValue.value!);
  }

  void _selectWorkout(List<Workout> workouts) {
    final index = workouts.indexWhere(
      (workout) => workout.id == widget.workoutId,
    );
    if (index == -1 || _selectedWorkout?.id == workouts[index].id) return;
    _selectedWorkout = workouts[index];
    _workoutType = _selectedWorkout!.type;
    unawaited(_restoreExistingSession(_selectedWorkout!));
  }

  Future<void> _restoreExistingSession(Workout workout) async {
    if (_restoreAttempted) return;
    _restoreAttempted = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final store = SharedPreferencesTimerStateStore(
        preferences,
        key: 'active_workout_timer:${workout.id}',
      );
      final persisted = await store.read();
      final savedPlan = await store.readPlan();
      if (!mounted) return;
      if (persisted == null || savedPlan == null) {
        if (persisted != null && savedPlan == null) await store.clear();
        return;
      }
      if (persisted.isTerminal) {
        await store.clear();
        return;
      }
      final controller = TimerSessionController(
        TimerEngine(savedPlan),
        store: store,
        now: _now,
        onEvents: (events) => unawaited(
          TimerCueService.handleEvents(
            events,
            player: _audioPlayer ??= AudioPlayer(),
          ),
        ),
      );
      _timerStore = store;
      _controller = controller;
      _startedAt = persisted.startedAt;
      _terminalHandled = false;
      controller.addListener(_onTimerChanged);
      await controller.restore();
      if (mounted) setState(() {});
    } on TimerPlanValidationException catch (error) {
      _showError(error.message);
    } on Object catch (error) {
      debugPrint('Error restoring workout timer: $error');
    }
  }

  TimerPlan? _buildPlan() {
    final workout = _selectedWorkout;
    if (workout == null) return null;
    if (widget.initialDuration != null && widget.initialDuration! > 0) {
      return TimerPlan.fromWorkout(
        workout.copyWith(duration: widget.initialDuration),
      );
    }
    return TimerPlan.fromWorkout(workout);
  }

  Future<void> _startTimer() async {
    final plan = _buildPlan();
    if (plan == null) {
      _showError('Workout tidak ditemukan.');
      return;
    }
    try {
      if (_controller == null) {
        final preferences = await SharedPreferences.getInstance();
        _timerStore = SharedPreferencesTimerStateStore(
          preferences,
          key: 'active_workout_timer:${_selectedWorkout!.id}',
        );
        _controller = TimerSessionController(
          TimerEngine(plan),
          store: _timerStore,
          now: _now,
          onEvents: (events) => unawaited(
            TimerCueService.handleEvents(
              events,
              player: _audioPlayer ??= AudioPlayer(),
            ),
          ),
        );
        _controller!.addListener(_onTimerChanged);
        _terminalHandled = false;
        _startedAt = _now();
      }
      await wakelockService.enableForSession();
      final controller = _controller!;
      if (controller.state.status == TimerSessionStatus.paused) {
        await controller.resume();
      } else {
        await controller.start();
      }
    } on TimerPlanValidationException catch (error) {
      _showError(error.message);
    }
  }

  Future<void> _pauseTimer() async {
    await _controller?.pause();
    await wakelockService.disableAfterSession();
  }

  Future<void> _finishTimer() async {
    await _controller?.finish();
  }

  Future<void> _recordAbandonedIfNeeded(TimerState state) async {
    final workout = _selectedWorkout;
    if (workout == null || state.isTerminal) return;
    if (state.status != TimerSessionStatus.running &&
        state.status != TimerSessionStatus.paused) {
      return;
    }
    if (state.elapsed <= Duration.zero) return;
    final completedExerciseCount = state.currentExerciseIndex;
    final history = WorkoutHistory(
      workoutId: workout.id,
      workoutName: workout.name,
      workoutType: workout.type.name,
      workoutSnapshot: workout.toJson(),
      startedAt: _startedAt,
      completedAt: DateTime.now(),
      duration: state.elapsed.inSeconds,
      totalRounds: state.completedRounds,
      status: WorkoutHistoryStatus.abandoned,
      completedExercises: workout.exercises
          .take(completedExerciseCount.clamp(0, workout.exercises.length))
          .map((exercise) => exercise.name)
          .toList(growable: false),
      score: {
        'elapsedSeconds': state.elapsed.inSeconds,
        'remainingSeconds': state.remaining?.inSeconds,
      },
    );
    try {
      await ref.read(workoutHistoryProvider.notifier).addHistoryEntry(history);
    } on Object catch (error) {
      debugPrint('Error recording abandoned workout: $error');
    }
  }

  Future<void> _resetTimer() async {
    final controller = _controller;
    if (controller != null) {
      await _recordAbandonedIfNeeded(controller.state);
    }
    await _controller?.reset();
    _controller?.dispose();
    _controller = null;
    _timerStore = null;
    await wakelockService.disableAfterSession();
    if (!mounted) return;
    setState(() {
      _terminalHandled = false;
      _startedAt = null;
    });
  }

  void _onTimerChanged() {
    final controller = _controller;
    if (!mounted || controller == null) return;
    setState(() {});
    if (!controller.state.isTerminal || _terminalHandled) return;
    _terminalHandled = true;
    unawaited(_finalizeWorkoutCompletion(controller.state));
  }

  Future<void> _finalizeWorkoutCompletion(TimerState timerState) async {
    await wakelockService.disableAfterSession();
    // Save history before clearing persisted state: clearing first would
    // lose the session entirely if the history write failed.
    try {
      await _saveWorkoutHistory(timerState);
    } on Object catch (error) {
      debugPrint('Error saving workout history: $error');
      if (mounted) _showError('Sesi tidak tersimpan ke riwayat: $error');
      return;
    }
    await _controller?.clearPersistedState();
    await _playCompletionSound();
    if (mounted) _showCompletionDialog(timerState);
  }

  Future<void> _saveWorkoutHistory(TimerState timerState) async {
    final workout = _selectedWorkout;
    if (workout == null) return;
    final completed = timerState.status == TimerSessionStatus.completed;
    final completedExerciseCount =
        timerState.currentExerciseIndex + (completed ? 1 : 0);
    final history = WorkoutHistory(
      workoutId: workout.id,
      workoutName: workout.name,
      workoutType: workout.type.name,
      workoutSnapshot: workout.toJson(),
      startedAt: _startedAt,
      completedAt: DateTime.now(),
      duration: timerState.elapsed.inSeconds,
      totalRounds: timerState.completedRounds,
      status: completed
          ? WorkoutHistoryStatus.completed
          : WorkoutHistoryStatus.finishedEarly,
      completedExercises: workout.exercises
          .take(completedExerciseCount.clamp(0, workout.exercises.length))
          .map((exercise) => exercise.name)
          .toList(growable: false),
      score: {
        'elapsedSeconds': timerState.elapsed.inSeconds,
        'remainingSeconds': timerState.remaining?.inSeconds,
      },
    );
    await ref.read(workoutHistoryProvider.notifier).addHistoryEntry(history);
  }

  Future<void> _playCompletionSound() async {
    if (!await TimerCueService.soundEnabled()) return;
    try {
      await (_audioPlayer ??= AudioPlayer()).play(
        AssetSource('sounds/timer_end.mp3'),
      );
    } catch (error) {
      debugPrint('Error playing completion sound: $error');
    }
  }

  void _showCompletionDialog(TimerState timerState) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          timerState.status == TimerSessionStatus.completed
              ? 'Workout Complete!'
              : 'Workout Finished',
        ),
        content: Text(
          'Session duration: ${_formatTime(timerState.elapsed.inSeconds)}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              unawaited(_resetTimer());
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatTime(int seconds) {
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  Color _getCardColor(BuildContext context) {
    final colors = context.workoutColors;
    return switch (_workoutType) {
      WorkoutType.amrap => colors.amrap,
      WorkoutType.forTime => colors.forTime,
      WorkoutType.tabata => colors.tabata,
      WorkoutType.emom => colors.emom,
      null => Theme.of(context).colorScheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<Workout>>>(workoutProvider, (_, next) {
      if (next is AsyncData<List<Workout>>) {
        _selectWorkout(next.value);
      }
    });
    final state = _timerState;
    final isRunning = state.status == TimerSessionStatus.running;
    final isComplete = state.isTerminal;
    return NeoScaffold(
      title: _selectedWorkout?.name ?? 'Workout',
      subtitle: isRunning
          ? 'Keep your rhythm and stay present.'
          : (isComplete ? 'Session saved.' : 'Ready when you are.'),
      showBackButton: true,
      actions: [
        IconButton(
          tooltip: 'Reset timer',
          icon: const Icon(Icons.refresh),
          onPressed: _resetTimer,
        ),
        const SizedBox(width: AppTheme.spacing8),
      ],
      body: _buildWorkoutContent(state),
    );
  }

  Widget _buildWorkoutContent(TimerState state) {
    final theme = Theme.of(context);
    final accent = _getCardColor(context);
    final exerciseIndex = state.currentExerciseIndex;
    final exerciseName =
        _selectedWorkout != null &&
            exerciseIndex < _selectedWorkout!.exercises.length
        ? _selectedWorkout!.exercises[exerciseIndex].name
        : null;
    final phase = state.phaseDuration == null || state.remaining == null
        ? null
        : state.phase;

    return AppPageShell(
      maxWidth: AppTheme.formMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            state.isTerminal
                ? 'COMPLETE'
                : (isRunning(state) ? 'IN PROGRESS' : 'READY'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppTheme.spacing12),
          TimerDisplay(
            time: state.status == TimerSessionStatus.ready
                ? _formatTime(_buildPlan()?.duration.inSeconds ?? 0)
                : _formatTime(state.elapsed.inSeconds),
            label: state.isTerminal
                ? 'COMPLETE'
                : (isRunning(state) ? 'IN PROGRESS' : 'READY'),
            supportingText: 'Elapsed time • Round ${state.currentRound}',
            accentColor: accent,
            icon: isRunning(state) ? Icons.play_arrow : Icons.pause,
            progress:
                state.phaseDuration != null &&
                    state.remaining != null &&
                    state.phaseDuration! > Duration.zero
                ? 1 -
                      state.remaining!.inSeconds /
                          state.phaseDuration!.inSeconds
                : null,
          ),
          if (phase != null) ...[
            const SizedBox(height: AppTheme.spacing16),
            NeoPanel(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacing16,
                vertical: AppTheme.spacing12,
              ),
              child: Row(
                children: [
                  Icon(
                    phase == TimerPhase.work
                        ? Icons.bolt
                        : Icons.self_improvement,
                    color: phase == TimerPhase.work
                        ? context.workoutColors.work
                        : context.workoutColors.rest,
                  ),
                  const SizedBox(width: AppTheme.spacing12),
                  Expanded(
                    child: Text(
                      phase == TimerPhase.work
                          ? 'WORK PHASE'
                          : phase.name.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: phase == TimerPhase.work
                            ? context.workoutColors.work
                            : context.workoutColors.rest,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Text(
                    _formatTime(state.remaining!.inSeconds),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (exerciseName != null) ...[
            const SizedBox(height: AppTheme.spacing16),
            NeoPanel(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacing16,
                vertical: AppTheme.spacing12,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.fitness_center_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppTheme.spacing12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current exercise',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          exerciseName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTheme.spacing24),
          TimerControls(
            isRunning: isRunning(state),
            isComplete: state.isTerminal,
            onStart: _startTimer,
            onPause: _pauseTimer,
            onFinish: _finishTimer,
            canFinish:
                !state.isTerminal &&
                (isRunning(state) || state.status == TimerSessionStatus.paused),
            onReset: _resetTimer,
          ),
        ],
      ),
    );
  }

  bool isRunning(TimerState state) =>
      state.status == TimerSessionStatus.running;
}
