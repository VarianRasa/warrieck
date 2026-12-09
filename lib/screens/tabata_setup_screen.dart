import 'package:flutter/material.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/constants.dart';
import '../widgets/time_picker_widget.dart';
import '../widgets/saved_timers_dropdown.dart';
import '../widgets/timer_completion_dialog.dart';
import '../widgets/timer_controls.dart';
import '../widgets/save_timer_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';
import '../widgets/timer_display.dart';
import '../widgets/timer_setup_actions.dart';

class TabataSetupScreen extends ConsumerStatefulWidget {
  const TabataSetupScreen({super.key});

  @override
  ConsumerState<TabataSetupScreen> createState() => _TabataSetupScreenState();
}

class _TabataSetupScreenState extends ConsumerState<TabataSetupScreen> {
  int _selectedRounds = 1;
  int _selectedWorkMinutes = 0;
  int _selectedWorkSeconds = 1;
  int _selectedRestMinutes = 0;
  int _selectedRestSeconds = 1;

  final List<int> _roundsOptions = List<int>.generate(21, (i) => i + 1); // 1-20
  final List<int> _minutesOptions = List<int>.generate(61, (i) => i); // 0-60
  final List<int> _secondsOptions = List<int>.generate(60, (i) => i); // 0-59

  // Tabata timer states
  bool _isTimerMode = false;
  bool _isRunning = false;
  bool _isComplete = false;
  int _currentRound = 1;
  bool _isWork = true;
  int _remainingSeconds = 0;
  Timer? _timer;
  final AudioPlayer _audioPlayer = AudioPlayer();

  void _resetAll() {
    setState(() {
      _selectedRounds = 1;
      _selectedWorkMinutes = 0;
      _selectedWorkSeconds = 1;
      _selectedRestMinutes = 0;
      _selectedRestSeconds = 1;
    });
  }

  void _onStartPressed() {
    setState(() {
      _isTimerMode = true;
      _isComplete = false;
      _currentRound = 1;
      _isWork = true;
      _remainingSeconds = _selectedWorkMinutes * 60 + _selectedWorkSeconds;
      _isRunning = true;
    });
    _startTimer();
  }

  Future<void> _playRoundChangeSound() async {
    await _audioPlayer.play(AssetSource('sounds/round_change.mp3'));
  }

  Future<void> _playEndSoundLoop() async {
    await _audioPlayer.setReleaseMode(ReleaseMode.loop);
    await _audioPlayer.play(AssetSource('sounds/timer_end.mp3'));
  }

  Future<void> _stopEndSound() async {
    await _audioPlayer.stop();
    await _audioPlayer.setReleaseMode(ReleaseMode.release);
  }

  void _restartTimer() {
    setState(() {
      _currentRound = 1;
      _isWork = true;
      _remainingSeconds = _selectedWorkMinutes * 60 + _selectedWorkSeconds;
      _isRunning = false;
      _isComplete = false;
      _isTimerMode = true;
    });
    _startTimer();
  }

  Future<void> _showTimerCompleteDialog() async {
    await _playEndSoundLoop();
    if (!mounted) return;
    final action = await showTimerCompletionDialog(context);
    if (!mounted || action == null) return;
    await _stopEndSound();
    if (action == TimerCompletionAction.restart) {
      _restartTimer();
    } else {
      setState(() {
        _isTimerMode = false;
        _isRunning = false;
        _isComplete = true;
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _isRunning = true);
    debugPrint('Starting timer with $_selectedRounds rounds'); // Debug print
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        if (_isWork) {
          debugPrint(
            'Work period finished for round $_currentRound',
          ); // Debug print
          _playRoundChangeSound();
          setState(() {
            _isWork = false;
            _remainingSeconds =
                _selectedRestMinutes * 60 + _selectedRestSeconds;
          });
        } else {
          debugPrint(
            'Rest period finished for round $_currentRound',
          ); // Debug print
          if (_currentRound < _selectedRounds) {
            _playRoundChangeSound();
            setState(() {
              _currentRound++;
              _isWork = true;
              _remainingSeconds =
                  _selectedWorkMinutes * 60 + _selectedWorkSeconds;
            });
            debugPrint(
              'Starting round $_currentRound of $_selectedRounds',
            ); // Debug print
          } else {
            debugPrint('All rounds completed'); // Debug print
            timer.cancel();
            setState(() {
              _isComplete = true;
              _isRunning = false;
            });
            _showTimerCompleteDialog();
          }
        }
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resumeTimer() {
    if (!_isRunning && !_isComplete) {
      _startTimer();
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isTimerMode = false;
      _isRunning = false;
      _isComplete = false;
      _currentRound = 1;
      _isWork = true;
      _remainingSeconds = 0;
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildTimerControls() {
    return TimerControls(
      isRunning: _isRunning,
      isComplete: _isComplete,
      onStart: _resumeTimer,
      onPause: _pauseTimer,
      onReset: _resetTimer,
    );
  }

  void _showSaveTimerDialog() {
    showDialog(
      context: context,
      builder: (context) => SaveTimerDialog(
        type: 'tabata',
        settings: {
          'rounds': _selectedRounds,
          'workMinutes': _selectedWorkMinutes,
          'workSeconds': _selectedWorkSeconds,
          'restMinutes': _selectedRestMinutes,
          'restSeconds': _selectedRestSeconds,
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('TABATA', style: theme.textTheme.titleLarge),
        backgroundColor: theme.colorScheme.surface,
        actions: [
          IconButton(
            tooltip: 'Save timer',
            icon: const Icon(Icons.bookmark_add),
            onPressed: _showSaveTimerDialog,
          ),
          SavedTimersDropdown(
            type: 'tabata',
            onTimerSelected: (timer) {
              setState(() {
                final settings = timer.settings;
                _selectedRounds = settings['rounds'] ?? 1;
                _selectedWorkMinutes = settings['workMinutes'] ?? 0;
                _selectedWorkSeconds = settings['workSeconds'] ?? 0;
                _selectedRestMinutes = settings['restMinutes'] ?? 0;
                _selectedRestSeconds = settings['restSeconds'] ?? 0;
              });
            },
          ),
        ],
      ),
      body: TimerPageShell(
        child: _isTimerMode ? _buildTimerView() : _buildSetupView(),
      ),
    );
  }

  Widget _buildSetupView() {
    final theme = Theme.of(context);
    final accent = context.workoutColors.tabata;

    Widget durationGroup({
      required String title,
      required int minutes,
      required int seconds,
      required ValueChanged<int> onMinutesChanged,
      required ValueChanged<int> onSecondsChanged,
    }) {
      return Card.outlined(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacing16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppTheme.spacing12),
              Row(
                children: [
                  Expanded(
                    child: TimePicker(
                      label: 'Minutes',
                      options: _minutesOptions,
                      selectedValue: minutes,
                      onSelectedItemChanged: onMinutesChanged,
                    ),
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  Expanded(
                    child: TimePicker(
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

    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Build your TABATA',
            subtitle: 'Alternate focused work with intentional recovery.',
            icon: Icons.fitness_center,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: _formatTime(_selectedWorkMinutes * 60 + _selectedWorkSeconds),
            label: 'WORK INTERVAL',
            supportingText: '$_selectedRounds rounds • rest between efforts',
            accentColor: accent,
            icon: Icons.bolt,
            prominent: false,
          ),
          const SizedBox(height: AppTheme.spacing16),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacing16),
              child: Row(
                children: [
                  Expanded(
                    child: TimePicker(
                      label: 'Rounds',
                      options: _roundsOptions,
                      selectedValue: _selectedRounds,
                      onSelectedItemChanged: (value) {
                        setState(() => _selectedRounds = value);
                      },
                    ),
                  ),
                  const SizedBox(width: AppTheme.controlGap),
                  Expanded(
                    child: Text(
                      'Work + rest\nrepeat with purpose',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacing16),
          durationGroup(
            title: 'Work interval',
            minutes: _selectedWorkMinutes,
            seconds: _selectedWorkSeconds,
            onMinutesChanged: (value) =>
                setState(() => _selectedWorkMinutes = value),
            onSecondsChanged: (value) =>
                setState(() => _selectedWorkSeconds = value),
          ),
          const SizedBox(height: AppTheme.spacing16),
          durationGroup(
            title: 'Rest interval',
            minutes: _selectedRestMinutes,
            seconds: _selectedRestSeconds,
            onMinutesChanged: (value) =>
                setState(() => _selectedRestMinutes = value),
            onSecondsChanged: (value) =>
                setState(() => _selectedRestSeconds = value),
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerSetupActions(onReset: _resetAll, onStart: _onStartPressed),
        ],
      ),
    );
  }

  Widget _buildTimerView() {
    final timeText = _formatTime(_remainingSeconds);
    final phaseColor = _isWork
        ? context.workoutColors.work
        : context.workoutColors.rest;
    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: _isWork ? 'WORK' : 'REST',
            subtitle: 'Round $_currentRound of $_selectedRounds',
            icon: _isWork ? Icons.bolt : Icons.self_improvement,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: timeText,
            label: _isWork ? 'WORK' : 'REST',
            supportingText: 'Round $_currentRound of $_selectedRounds',
            accentColor: phaseColor,
            icon: _isWork ? Icons.play_arrow : Icons.pause,
          ),
          const SizedBox(height: AppTheme.spacing24),
          _buildTimerControls(),
        ],
      ),
    );
  }
}
