import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/constants.dart';
import '../main.dart' show wakelockService;
import '../models/workout_history.dart';
import '../providers/workout_history_provider.dart';
import '../services/timer_cue_service.dart';
import '../timer/timer_engine.dart';
import '../timer/timer_session_controller.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/save_timer_dialog.dart';
import '../widgets/saved_timers_dropdown.dart';
import '../widgets/time_picker_widget.dart';
import '../widgets/timer_completion_dialog.dart';
import '../widgets/timer_controls.dart';
import '../widgets/timer_display.dart';
import '../widgets/timer_setup_actions.dart';
import '../theme/app_theme.dart';

class StandaloneTimerScreen extends ConsumerStatefulWidget {
  final TimerMode mode;
  final String savedTimerType;
  final DateTime Function()? timerNow;

  const StandaloneTimerScreen({
    super.key,
    required this.mode,
    required this.savedTimerType,
    this.timerNow,
  });

  @override
  ConsumerState<StandaloneTimerScreen> createState() =>
      _StandaloneTimerScreenState();
}

class _StandaloneTimerScreenState extends ConsumerState<StandaloneTimerScreen>
    with WidgetsBindingObserver {
  DateTime _now() => widget.timerNow?.call() ?? DateTime.now();
  int _minutes = 1;
  int _seconds = 0;
  int _rounds = 1;
  int _workMinutes = 0;
  int _workSeconds = 20;
  int _restMinutes = 0;
  int _restSeconds = 10;
  bool _noTimeCap = false;
  bool _isTimerMode = false;
  bool _terminalHandled = false;
  TimerSessionController? _controller;
  DateTime? _startedAt;
  AudioPlayer? _audioPlayer;
  SharedPreferencesTimerStateStore? _timerStore;
  bool _restoreAttempted = false;

  List<int> get _minutesOptions => List<int>.generate(61, (index) => index);
  List<int> get _secondsOptions => List<int>.generate(60, (index) => index);
  List<int> get _roundOptions => List<int>.generate(20, (index) => index + 1);

  String get _title => switch (widget.mode) {
    TimerMode.amrap => 'AMRAP',
    TimerMode.forTime => 'FOR TIME',
    TimerMode.tabata => 'TABATA',
    TimerMode.emom => 'EMOM',
  };

  Color _accent(BuildContext context) => switch (widget.mode) {
    TimerMode.amrap => context.workoutColors.amrap,
    TimerMode.forTime => context.workoutColors.forTime,
    TimerMode.tabata => context.workoutColors.tabata,
    TimerMode.emom => context.workoutColors.emom,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreSavedSession());
    if (widget.mode == TimerMode.tabata) {
      _rounds = 8;
    } else if (widget.mode == TimerMode.emom) {
      _rounds = 10;
      _minutes = 1;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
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

  Future<void> _restoreSavedSession() async {
    if (_restoreAttempted) return;
    _restoreAttempted = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final store = SharedPreferencesTimerStateStore(
        preferences,
        key: 'active_timer:${widget.mode.name}',
      );
      final persisted = await store.read();
      final savedPlan = await store.readPlan();
      if (!mounted || persisted == null || savedPlan == null) {
        if (persisted != null && savedPlan == null) await store.clear();
        return;
      }
      if (persisted.isTerminal) {
        await store.clear();
        return;
      }
      _timerStore = store;
      _syncFieldsFromPlan(savedPlan);
      final controller = TimerSessionController(
        TimerEngine(savedPlan),
        store: store,
        now: _now,
        onEvents: (events) => unawaited(
          TimerCueService.handleEvents(events, player: _audioPlayerInstance()),
        ),
      );
      _controller = controller;
      _startedAt = persisted.startedAt;
      _terminalHandled = false;
      controller.addListener(_onControllerChanged);
      await controller.restore();
      if (mounted) setState(() => _isTimerMode = true);
    } on TimerPlanValidationException catch (error) {
      _showError(error.message);
    } on Object catch (error) {
      debugPrint('Error restoring standalone timer: $error');
    }
  }

  AudioPlayer _audioPlayerInstance() => _audioPlayer ??= AudioPlayer();

  /// Restored sessions must drive the setup fields too: FOR TIME no-cap
  /// detection, round counts, and the history snapshot all read these
  /// fields, so leaving them at defaults corrupts a resumed session.
  void _syncFieldsFromPlan(TimerPlan plan) {
    _minutes = plan.duration.inMinutes.clamp(0, 60);
    _seconds = (plan.duration.inSeconds % 60).clamp(0, 59);
    _rounds = plan.rounds.clamp(1, 20);
    _workMinutes = plan.workTime.inMinutes.clamp(0, 60);
    _workSeconds = (plan.workTime.inSeconds % 60).clamp(0, 59);
    _restMinutes = plan.restTime.inMinutes.clamp(0, 60);
    _restSeconds = (plan.restTime.inSeconds % 60).clamp(0, 59);
    _noTimeCap =
        widget.mode == TimerMode.forTime && plan.duration <= Duration.zero;
  }

  TimerPlan _buildPlan() {
    final duration = Duration(minutes: _minutes, seconds: _seconds);
    return switch (widget.mode) {
      TimerMode.amrap => TimerPlan(mode: TimerMode.amrap, duration: duration),
      TimerMode.forTime => TimerPlan(
        mode: TimerMode.forTime,
        duration: _noTimeCap ? Duration.zero : duration,
      ),
      TimerMode.tabata => TimerPlan(
        mode: TimerMode.tabata,
        rounds: _rounds,
        workTime: Duration(minutes: _workMinutes, seconds: _workSeconds),
        restTime: Duration(minutes: _restMinutes, seconds: _restSeconds),
      ),
      TimerMode.emom => TimerPlan(
        mode: TimerMode.emom,
        rounds: _rounds,
        intervalTime: duration,
      ),
    };
  }

  Future<void> _startSession() async {
    // A 0:00 cap without the no-time-cap toggle would silently become an
    // uncapped session; require an explicit choice instead.
    if (widget.mode == TimerMode.forTime &&
        !_noTimeCap &&
        _minutes == 0 &&
        _seconds == 0) {
      _showError('Set a time cap or enable "No time cap".');
      return;
    }
    try {
      final plan = _buildPlan();
      _disposeController();
      _terminalHandled = false;
      final preferences = await SharedPreferences.getInstance();
      _timerStore = SharedPreferencesTimerStateStore(
        preferences,
        key: 'active_timer:${widget.mode.name}',
      );
      final controller = TimerSessionController(
        TimerEngine(plan),
        store: _timerStore,
        now: _now,
        onEvents: (events) => unawaited(
          TimerCueService.handleEvents(events, player: _audioPlayerInstance()),
        ),
      );
      _startedAt = _now();
      controller.addListener(_onControllerChanged);
      _controller = controller;
      setState(() => _isTimerMode = true);
      await wakelockService.enableForSession();
      await controller.start();
    } on TimerPlanValidationException catch (error) {
      _showError(error.message);
    }
  }

  Future<void> _resumeOrStart() async {
    final controller = _controller;
    if (controller == null) {
      await _startSession();
      return;
    }
    if (controller.state.status == TimerSessionStatus.paused) {
      await controller.resume();
    } else if (controller.state.status == TimerSessionStatus.ready) {
      await controller.start();
    }
    await wakelockService.enableForSession();
  }

  Future<void> _pauseSession() async {
    await _controller?.pause();
    await wakelockService.disableAfterSession();
  }

  Future<void> _finishSession() async {
    await _controller?.finish();
  }

  Future<void> _recordAbandonedIfNeeded(TimerState state) async {
    if (state.isTerminal || state.elapsed <= Duration.zero) return;
    if (state.status != TimerSessionStatus.running &&
        state.status != TimerSessionStatus.paused) {
      return;
    }
    final plan = _controller?.engine.plan ?? _buildPlan();
    final history = WorkoutHistory(
      workoutId: 'standalone:${widget.mode.name}',
      workoutName: _title,
      workoutType: widget.mode.name,
      workoutSnapshot: {
        'mode': widget.mode.name,
        'duration': plan.duration.inSeconds,
        'rounds': plan.rounds,
        'workTime': plan.workTime.inSeconds,
        'restTime': plan.restTime.inSeconds,
        'intervalTime': plan.intervalTime.inSeconds,
        'noTimeCap':
            widget.mode == TimerMode.forTime && plan.duration <= Duration.zero,
      },
      completedAt: DateTime.now(),
      startedAt: state.startedAt ?? _startedAt,
      duration: state.elapsed.inSeconds,
      totalRounds: state.completedRounds,
      status: WorkoutHistoryStatus.abandoned,
      score: {
        'elapsedSeconds': state.elapsed.inSeconds,
        'remainingSeconds': state.remaining?.inSeconds,
      },
    );
    try {
      await ref.read(workoutHistoryProvider.notifier).addHistoryEntry(history);
    } on Object catch (error) {
      debugPrint('Error recording abandoned standalone timer: $error');
    }
  }

  Future<void> _resetSession() async {
    final controller = _controller;
    if (controller != null) {
      await _recordAbandonedIfNeeded(controller.state);
    }
    await _controller?.reset();
    await wakelockService.disableAfterSession();
    _disposeController();
    if (!mounted) return;
    setState(() {
      _isTimerMode = false;
      _terminalHandled = false;
    });
  }

  void _disposeController() {
    final controller = _controller;
    if (controller == null) return;
    controller.removeListener(_onControllerChanged);
    controller.dispose();
    _controller = null;
    _timerStore = null;
  }

  void _onControllerChanged() {
    final controller = _controller;
    if (!mounted || controller == null) return;
    setState(() {});
    if (!controller.state.isTerminal || _terminalHandled) return;
    _terminalHandled = true;
    unawaited(_handleTerminal(controller.state));
  }

  Future<void> _handleTerminal(TimerState state) async {
    await wakelockService.disableAfterSession();
    // Persist history before anything destructive. The persisted timer
    // state is cleared only after the dialog choice is known, so a failed
    // history write (or a dialog that never returns) cannot lose the
    // session silently.
    final plan = _controller?.engine.plan ?? _buildPlan();
    final isCompleted = state.status == TimerSessionStatus.completed;
    final history = WorkoutHistory(
      workoutId: 'standalone:${widget.mode.name}',
      workoutName: _title,
      workoutType: widget.mode.name,
      workoutSnapshot: {
        'mode': widget.mode.name,
        'duration': plan.duration.inSeconds,
        'rounds': plan.rounds,
        'workTime': plan.workTime.inSeconds,
        'restTime': plan.restTime.inSeconds,
        'intervalTime': plan.intervalTime.inSeconds,
        'noTimeCap':
            widget.mode == TimerMode.forTime && plan.duration <= Duration.zero,
      },
      completedAt: DateTime.now(),
      startedAt: state.startedAt ?? _startedAt,
      duration: state.elapsed.inSeconds,
      totalRounds: state.completedRounds,
      status: isCompleted
          ? WorkoutHistoryStatus.completed
          : WorkoutHistoryStatus.finishedEarly,
      score: {
        'elapsedSeconds': state.elapsed.inSeconds,
        'remainingSeconds': state.remaining?.inSeconds,
      },
    );
    try {
      await ref.read(workoutHistoryProvider.notifier).addHistoryEntry(history);
    } on Object catch (error) {
      debugPrint('Error saving standalone timer history: $error');
      if (mounted) {
        _showError('Sesi tidak tersimpan ke riwayat: $error');
      }
      return;
    }
    if (await TimerCueService.soundEnabled()) {
      try {
        await _audioPlayerInstance().play(AssetSource('sounds/timer_end.mp3'));
      } catch (_) {
        // Audio is a cue, not a reason to lose a completed session.
      }
    }
    if (!mounted) return;
    final action = await showTimerCompletionDialog(
      context,
      title: '$_title selesai',
      message:
          '${isCompleted ? 'Sesi selesai' : 'Sesi dihentikan'} dalam ${_formatTime(state.elapsed.inSeconds)}.',
    );
    if (!mounted) return;
    await _controller?.clearPersistedState();
    if (action == TimerCompletionAction.restart) {
      await _resetSession();
      await _startSession();
    } else {
      await _resetSession();
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _loadSavedTimer(Map<String, dynamic> settings) {
    int value(Object? raw, int fallback) {
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      return int.tryParse(raw?.toString() ?? '') ?? fallback;
    }

    setState(() {
      _minutes = value(settings['minutes'], _minutes).clamp(0, 60);
      _seconds = value(settings['seconds'], _seconds).clamp(0, 59);
      _rounds = value(settings['rounds'], _rounds).clamp(1, 20);
      _workMinutes = value(settings['workMinutes'], _workMinutes).clamp(0, 60);
      _workSeconds = value(settings['workSeconds'], _workSeconds).clamp(0, 59);
      _restMinutes = value(settings['restMinutes'], _restMinutes).clamp(0, 60);
      _restSeconds = value(settings['restSeconds'], _restSeconds).clamp(0, 59);
      _noTimeCap = settings['noTimeCap'] == true;
    });
  }

  void _showSaveTimerDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => SaveTimerDialog(
        type: widget.savedTimerType,
        settings: {
          'minutes': _minutes,
          'seconds': _seconds,
          'rounds': _rounds,
          'workMinutes': _workMinutes,
          'workSeconds': _workSeconds,
          'restMinutes': _restMinutes,
          'restSeconds': _restSeconds,
          'noTimeCap': _noTimeCap,
        },
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remaining = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remaining';
  }

  static const _modeRoutes = <TimerMode, String>{
    TimerMode.tabata: '/tabata-setup',
    TimerMode.amrap: '/amrap-setup',
    TimerMode.forTime: '/for-time-setup',
    TimerMode.emom: '/emom-setup',
  };

  static const _modeLabels = <TimerMode, String>{
    TimerMode.tabata: 'TABATA',
    TimerMode.amrap: 'AMRAP',
    TimerMode.forTime: 'FOR TIME',
    TimerMode.emom: 'EMOM',
  };

  @override
  Widget build(BuildContext context) {
    // Below the medium breakpoint the header has no room for the mode
    // strip beside the title, so the strip becomes a full-width row above
    // the body where every segment keeps a comfortable share of the width.
    final compact =
        MediaQuery.sizeOf(context).width < AppTheme.breakpointMedium;
    final body = TimerPageShell(
      child: _isTimerMode ? _buildTimerView() : _buildSetupView(),
    );
    return NeoScaffold(
      title: 'Interval Timer Studio',
      subtitle: _subtitle,
      actions: [
        if (!compact) Flexible(child: _buildModeTabs(context)),
        IconButton(
          tooltip: 'Save timer',
          icon: const Icon(Icons.bookmark_add),
          onPressed: _showSaveTimerDialog,
        ),
        SavedTimersDropdown(
          type: widget.savedTimerType,
          onTimerSelected: (timer) => _loadSavedTimer(timer.settings),
        ),
        const SizedBox(width: AppTheme.spacing8),
      ],
      body: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.pagePaddingCompact,
                    AppTheme.spacing12,
                    AppTheme.pagePaddingCompact,
                    0,
                  ),
                  child: _buildModeTabs(context),
                ),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }

  /// Mode switcher from the Figma studio header: TABATA / AMRAP / FOR TIME /
  /// EMOM segments, active segment filled cyan. Navigates between the
  /// per-mode setup routes so each mode keeps its own screen instance.
  ///
  /// The cyan fill is a single sliding indicator shared by all segments: it
  /// glides to the selected mode on the DESIGN.md state-change token
  /// (100ms ease-out) instead of snapping, and each label cross-fades its
  /// color with it. Under reduced motion the indicator is already in place
  /// and only the color change remains.
  Widget _buildModeTabs(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final modes = TimerMode.values;
    final activeIndex = modes.indexOf(widget.mode);
    final segments = <Widget>[];
    for (final mode in modes) {
      final isActive = mode == widget.mode;
      segments.add(
        Semantics(
          button: true,
          selected: isActive,
          child: InkWell(
            onTap: isActive
                ? null
                : () {
                    final path = _modeRoutes[mode];
                    if (path != null && mounted) context.go(path);
                  },
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacing16,
                vertical: AppTheme.spacing8,
              ),
              child: AnimatedDefaultTextStyle(
                duration: reduceMotion
                    ? Duration.zero
                    : AppTheme.shortAnimation,
                curve: Curves.easeOut,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: isActive ? scheme.onPrimary : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
                child: Text(
                  _modeLabels[mode]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isActive
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      key: const ValueKey('timer-mode-tabs'),
      margin: const EdgeInsetsDirectional.only(
        top: AppTheme.spacing4,
        end: AppTheme.spacing8,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      // Segments share the available width instead of FittedBox: labels
      // keep their size (ellipsis only at extreme scales) and every mode
      // stays visible and tappable without scrolling the strip.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / modes.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: reduceMotion
                    ? Duration.zero
                    : AppTheme.shortAnimation,
                curve: Curves.easeOut,
                left: segmentWidth * activeIndex,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: ColoredBox(color: scheme.primary),
              ),
              Row(
                children: [
                  for (final segment in segments) Expanded(child: segment),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSetupView() {
    final accent = _accent(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacing12,
                  vertical: AppTheme.spacing4,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon, size: 14, color: scheme.onPrimaryContainer),
                    const SizedBox(width: AppTheme.spacing8),
                    Flexible(
                      child: Text(
                        _setupLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Sound cues',
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: _showSaveTimerDialog,
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spacing16),
        TimerDisplay(
          time: _setupDisplay,
          accentColor: accent,
          icon: _icon,
          prominent: false,
          progress: widget.mode == TimerMode.tabata
              ? _tabataWorkFraction
              : null,
          restMarkers: widget.mode == TimerMode.tabata
              ? [_tabataWorkFraction]
              : const [],
        ),
        const SizedBox(height: AppTheme.spacing16),
        Row(
          children: [
            Flexible(
              child: Text(
                'ROUND 01 / ${_rounds.toString().padLeft(2, '0')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.secondary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                '$_setupTotal TOTAL',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
    return AppPageShell(
      framed: false,
      maxWidth: AppTheme.timerMaxWidth,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 760) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                preview,
                const SizedBox(height: AppTheme.spacing24),
                _buildSetupColumn(),
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      preview,
                      const SizedBox(height: AppTheme.spacing16),
                      _buildSetupActions(),
                    ],
                  ),
                ),
                Container(
                  key: const Key('timer-setup-divider'),
                  width: AppTheme.hairlineWidth,
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacing24,
                  ),
                  color: scheme.outlineVariant,
                ),
                Expanded(
                  flex: 4,
                  child: _buildSetupColumn(includeActions: false),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  double get _tabataWorkFraction {
    final work = _workMinutes * 60 + _workSeconds;
    final rest = _restMinutes * 60 + _restSeconds;
    if (work + rest <= 0) return 0;
    return work / (work + rest);
  }

  String get _setupTotal {
    final total = switch (widget.mode) {
      TimerMode.tabata =>
        _rounds *
            (_workMinutes * 60 +
                _workSeconds +
                _restMinutes * 60 +
                _restSeconds),
      TimerMode.emom => _rounds * (_minutes * 60 + _seconds),
      TimerMode.amrap || TimerMode.forTime => _minutes * 60 + _seconds,
    };
    return _formatTime(total);
  }

  /// The "Interval Setup" panel of the Figma studio: settings groups inside
  /// the right-hand framed panel, with a save-preset footer.

  /// The Reset/Start bar of the studio. In the wide layout it sits in the
  /// left display column under the ROUND/TOTAL line (Figma); in the stacked
  /// layout it follows the setup panel.
  Widget _buildSetupActions() {
    return TimerSetupActions(
      onReset: _resetConfiguration,
      onStart: _startSession,
      startLabel: 'Start',
    );
  }

  Widget _buildSetupColumn({bool includeActions = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSetupPanel(),
        if (includeActions) ...[
          const SizedBox(height: AppTheme.spacing16),
          _buildSetupActions(),
        ],
      ],
    );
  }

  Widget _buildSetupPanel() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      color: scheme.surfaceContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Interval Setup',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              NeoTag(_title),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppTheme.spacing16),
          _buildSettingsCard(),
          const SizedBox(height: AppTheme.spacing16),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppTheme.spacing16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Save preset for quick access',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Flexible(
                child: TextButton.icon(
                  onPressed: _showSaveTimerDialog,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: const Text(
                    'Save Routine',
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

  /// One framed setting group inside the setup panel: recessed obsidian
  /// fill with a bold 2px slate border.
  Widget _settingPanel(Widget child) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }

  Widget _buildSettingsCard() {
    final theme = Theme.of(context);
    switch (widget.mode) {
      case TimerMode.amrap:
        return _durationCard(
          'Time limit',
          _minutes,
          _seconds,
          (minutes) {
            setState(() => _minutes = minutes);
          },
          (seconds) {
            setState(() => _seconds = seconds);
          },
        );
      case TimerMode.forTime:
        return Column(
          children: [
            _settingPanel(
              CheckboxListTile(
                value: _noTimeCap,
                title: const Text('No time cap'),
                subtitle: const Text('Count up until you choose to finish.'),
                onChanged: (value) =>
                    setState(() => _noTimeCap = value ?? false),
              ),
            ),
            const SizedBox(height: AppTheme.spacing12),
            _durationCard(
              'Time cap',
              _minutes,
              _seconds,
              (minutes) {
                setState(() => _minutes = minutes);
              },
              (seconds) {
                setState(() => _seconds = seconds);
              },
              enabled: !_noTimeCap,
            ),
          ],
        );
      case TimerMode.tabata:
        return Column(
          children: [
            _roundCard(theme),
            const SizedBox(height: AppTheme.spacing12),
            _durationCard(
              'Work interval',
              _workMinutes,
              _workSeconds,
              (value) {
                setState(() => _workMinutes = value);
              },
              (value) {
                setState(() => _workSeconds = value);
              },
            ),
            const SizedBox(height: AppTheme.spacing12),
            _durationCard(
              'Rest interval',
              _restMinutes,
              _restSeconds,
              (value) {
                setState(() => _restMinutes = value);
              },
              (value) {
                setState(() => _restSeconds = value);
              },
            ),
          ],
        );
      case TimerMode.emom:
        return Column(
          children: [
            _roundCard(theme),
            const SizedBox(height: AppTheme.spacing12),
            _durationCard(
              'Interval',
              _minutes,
              _seconds,
              (minutes) {
                setState(() => _minutes = minutes);
              },
              (seconds) {
                setState(() => _seconds = seconds);
              },
            ),
          ],
        );
    }
  }

  Widget _roundCard(ThemeData theme) {
    return _settingPanel(
      Padding(
        padding: const EdgeInsets.all(AppTheme.spacing16),
        child: Row(
          children: [
            Expanded(
              child: TimePicker(
                label: 'Rounds',
                options: _roundOptions,
                selectedValue: _rounds,
                onSelectedItemChanged: (value) =>
                    setState(() => _rounds = value),
              ),
            ),
            const SizedBox(width: AppTheme.controlGap),
            Expanded(
              child: Text(
                'Repeat the interval with consistent effort.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _durationCard(
    String title,
    int minutes,
    int seconds,
    ValueChanged<int> onMinutesChanged,
    ValueChanged<int> onSecondsChanged, {
    bool enabled = true,
  }) {
    return _settingPanel(
      Padding(
        padding: const EdgeInsets.all(AppTheme.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppTheme.spacing12),
            Row(
              children: [
                Expanded(
                  child: TimePicker(
                    enabled: enabled,
                    label: 'Minutes',
                    options: _minutesOptions,
                    selectedValue: minutes,
                    onSelectedItemChanged: onMinutesChanged,
                  ),
                ),
                const SizedBox(width: AppTheme.controlGap),
                Expanded(
                  child: TimePicker(
                    enabled: enabled,
                    label: 'Seconds',
                    options: _secondsOptions,
                    selectedValue: seconds,
                    onSelectedItemChanged: onSecondsChanged,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerView() {
    final controller = _controller;
    final state = controller?.state ?? TimerState.ready();
    final remaining = state.remaining?.inSeconds ?? 0;
    final display = widget.mode == TimerMode.forTime && _noTimeCap
        ? _formatTime(state.elapsed.inSeconds)
        : (state.remaining == null && state.status == TimerSessionStatus.ready
              ? _setupDisplay
              : _formatTime(remaining));
    final isRunning = state.status == TimerSessionStatus.running;
    final isComplete = state.isTerminal;
    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _phaseLabel(state, isRunning, isComplete),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _phaseAccent(context, state, isRunning),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppTheme.spacing12),
          TimerDisplay(
            time: display,
            label: _phaseLabel(state, isRunning, isComplete),
            supportingText: _supportingText(state),
            accentColor: _phaseAccent(context, state, isRunning),
            icon: isRunning ? Icons.play_arrow : Icons.pause,
            progress: _phaseProgress(state),
            restMarkers: _restMarkers(state),
          ),
          const SizedBox(height: AppTheme.spacing24),
          _buildRunStats(state, display),
          const SizedBox(height: AppTheme.spacing24),
          TimerControls(
            isRunning: isRunning,
            isComplete: isComplete,
            onStart: _resumeOrStart,
            onPause: _pauseSession,
            onFinish: _finishSession,
            canFinish: !isComplete,
            onReset: _resetSession,
          ),
        ],
      ),
    );
  }

  double? _phaseProgress(TimerState state) {
    final total = state.phaseDuration;
    final remaining = state.remaining;
    if (total == null || remaining == null || total <= Duration.zero) {
      return null;
    }
    return 1 - remaining.inSeconds / total.inSeconds;
  }

  List<double> _restMarkers(TimerState state) {
    if (widget.mode != TimerMode.tabata) return const [];
    final work = _workMinutes * 60 + _workSeconds;
    final rest = _restMinutes * 60 + _restSeconds;
    if (work + rest <= 0) return const [];
    return [work / (work + rest)];
  }

  /// Bottom cells of the reference comp: REMAINING readout and the cycle
  /// count, printed large under one hairline.
  Widget _buildRunStats(TimerState state, String display) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cycles = switch (widget.mode) {
      TimerMode.tabata || TimerMode.emom => '${state.currentRound}/$_rounds',
      _ => _formatTime(state.elapsed.inSeconds),
    };
    final cyclesLabel = switch (widget.mode) {
      TimerMode.tabata || TimerMode.emom => 'CYCLES',
      _ => 'ELAPSED',
    };
    Widget cell(String label, String value) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppTheme.spacing4),
          Text(
            value,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.only(top: AppTheme.spacing16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(child: cell('REMAINING', display)),
          Expanded(child: cell(cyclesLabel, cycles)),
        ],
      ),
    );
  }

  String get _setupDisplay {
    if (widget.mode == TimerMode.forTime && _noTimeCap) return '∞';
    if (widget.mode == TimerMode.tabata) {
      return _formatTime(_workMinutes * 60 + _workSeconds);
    }
    return _formatTime(_minutes * 60 + _seconds);
  }

  String get _setupLabel => switch (widget.mode) {
    TimerMode.amrap => 'READY TO TRAIN',
    TimerMode.forTime => _noTimeCap ? 'NO TIME CAP' : 'READY TO TRAIN',
    TimerMode.tabata => 'WORK INTERVAL',
    TimerMode.emom => 'TIME PER ROUND',
  };

  String get _subtitle => switch (widget.mode) {
    TimerMode.amrap => 'Set a focused time window and keep moving.',
    TimerMode.forTime => 'Choose a cap or train without a time limit.',
    TimerMode.tabata => 'Alternate focused work with intentional recovery.',
    TimerMode.emom => 'Repeat a precise interval for every round.',
  };

  IconData get _icon => switch (widget.mode) {
    TimerMode.amrap => Icons.timer,
    TimerMode.forTime => Icons.speed,
    TimerMode.tabata => Icons.fitness_center,
    TimerMode.emom => Icons.update,
  };

  String _phaseLabel(TimerState state, bool isRunning, bool isComplete) {
    if (isComplete) return 'COMPLETE';
    if (!isRunning) return 'PAUSED';
    return switch (widget.mode) {
      TimerMode.tabata => state.phase == TimerPhase.work ? 'WORK' : 'REST',
      TimerMode.emom => 'ROUND ${state.currentRound}',
      _ => 'GO',
    };
  }

  Color _phaseAccent(BuildContext context, TimerState state, bool isRunning) {
    if (widget.mode == TimerMode.tabata && isRunning) {
      return state.phase == TimerPhase.work
          ? context.workoutColors.work
          : context.workoutColors.rest;
    }
    return _accent(context);
  }

  String _supportingText(TimerState state) {
    if (widget.mode == TimerMode.tabata) {
      return '${state.phase == TimerPhase.work ? 'Work' : 'Rest'} • Round ${state.currentRound} of $_rounds';
    }
    if (widget.mode == TimerMode.emom) {
      return 'Round ${state.currentRound} of $_rounds';
    }
    return 'Elapsed ${_formatTime(state.elapsed.inSeconds)}';
  }

  Future<void> _resetConfiguration() async {
    await _resetSession();
    if (!mounted) return;
    setState(() {
      // 1:00 is a valid duration for every mode that uses _minutes
      // (AMRAP/EMOM require > 0; FOR TIME 0 would mean uncapped).
      _minutes = 1;
      _seconds = 0;
      _rounds = widget.mode == TimerMode.tabata
          ? 8
          : (widget.mode == TimerMode.emom ? 10 : 1);
      _workMinutes = 0;
      _workSeconds = 20;
      _restMinutes = 0;
      _restSeconds = 10;
      _noTimeCap = false;
    });
  }
}
