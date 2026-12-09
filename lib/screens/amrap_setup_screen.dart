import 'package:flutter/material.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/constants.dart';
import '../widgets/time_picker_widget.dart';
import '../widgets/save_timer_dialog.dart';
import '../widgets/saved_timers_dropdown.dart';
import '../widgets/timer_completion_dialog.dart';
import '../widgets/timer_controls.dart';
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';
import '../widgets/timer_display.dart';
import '../widgets/timer_setup_actions.dart';
import '../theme/app_theme.dart';

class AmrapSetupScreen extends ConsumerStatefulWidget {
  const AmrapSetupScreen({super.key});

  @override
  ConsumerState<AmrapSetupScreen> createState() => _AmrapSetupScreenState();
}

class _AmrapSetupScreenState extends ConsumerState<AmrapSetupScreen> {
  int _selectedMinutes = 1;
  int _selectedSeconds = 0;

  final List<int> _minutesOptions = List<int>.generate(61, (i) => i);
  final List<int> _secondsOptions = List<int>.generate(60, (i) => i);

  // Timer states
  bool _isTimerMode = false;
  int _remainingSeconds = 0;
  Timer? _timer;
  bool _isRunning = false;

  final AudioPlayer _audioPlayer = AudioPlayer();

  Future<void> _playEndSoundLoop() async {
    await _audioPlayer.setReleaseMode(ReleaseMode.loop);
    await _audioPlayer.play(AssetSource('sounds/timer_end.mp3'));
  }

  Future<void> _stopEndSound() async {
    await _audioPlayer.stop();
    await _audioPlayer.setReleaseMode(ReleaseMode.release);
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
      });
    }
  }

  void _restartTimer() {
    setState(() {
      _remainingSeconds = (_selectedMinutes * 60) + _selectedSeconds;
      _isRunning = false;
    });
    _startTimer();
  }

  void _startTimer() {
    if (_isRunning) return;
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        _showTimerCompleteDialog();
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isTimerMode = false;
      _isRunning = false;
      _selectedMinutes = 0;
      _selectedSeconds = 0;
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _onStartPressed() {
    setState(() {
      _isTimerMode = true;
      _remainingSeconds = (_selectedMinutes * 60) + _selectedSeconds;
      _isRunning = false;
    });
    _startTimer();
  }

  void _showSaveTimerDialog() {
    showDialog(
      context: context,
      builder: (context) => SaveTimerDialog(
        type: 'amrap',
        settings: {'minutes': _selectedMinutes, 'seconds': _selectedSeconds},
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
        title: Text('AMRAP', style: theme.textTheme.titleLarge),
        backgroundColor: theme.colorScheme.surface,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
        actions: [
          IconButton(
            tooltip: 'Save timer',
            icon: const Icon(Icons.bookmark_add),
            onPressed: _showSaveTimerDialog,
          ),
          SavedTimersDropdown(
            type: 'amrap',
            onTimerSelected: (timer) {
              setState(() {
                final settings = timer.settings;
                _selectedMinutes = settings['minutes'] ?? 0;
                _selectedSeconds = settings['seconds'] ?? 0;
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
    final accent = context.workoutColors.amrap;

    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Build your AMRAP',
            subtitle: 'Set a focused time window and keep moving.',
            icon: Icons.timer,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: _formatTime((_selectedMinutes * 60) + _selectedSeconds),
            label: 'READY TO TRAIN',
            supportingText: 'As many rounds and reps as possible',
            accentColor: accent,
            icon: Icons.bolt,
            prominent: false,
          ),
          const SizedBox(height: AppTheme.spacing24),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacing16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Time limit', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppTheme.spacing12),
                  Row(
                    children: [
                      Expanded(
                        child: TimePicker(
                          label: 'Minutes',
                          options: _minutesOptions,
                          selectedValue: _selectedMinutes,
                          onSelectedItemChanged: (value) {
                            setState(() => _selectedMinutes = value);
                          },
                        ),
                      ),
                      const SizedBox(width: AppTheme.controlGap),
                      Expanded(
                        child: TimePicker(
                          label: 'Seconds',
                          options: _secondsOptions,
                          selectedValue: _selectedSeconds,
                          onSelectedItemChanged: (value) {
                            setState(() => _selectedSeconds = value);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerSetupActions(
            onReset: () {
              setState(() {
                _selectedMinutes = 0;
                _selectedSeconds = 0;
              });
            },
            onStart: _onStartPressed,
          ),
        ],
      ),
    );
  }

  Widget _buildTimerView() {
    final theme = Theme.of(context);
    final accent = context.workoutColors.amrap;

    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'AMRAP in progress',
            subtitle: _isRunning
                ? 'Stay steady. Keep stacking quality rounds.'
                : 'Paused — ready when you are.',
            icon: _isRunning ? Icons.bolt : Icons.pause_circle_outline,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: _formatTime(_remainingSeconds),
            label: _isRunning ? 'GO' : 'PAUSED',
            supportingText: 'Time remaining',
            accentColor: accent,
            icon: _isRunning ? Icons.play_arrow : Icons.pause,
          ),
          const SizedBox(height: AppTheme.spacing24),
          Text(
            _isRunning ? 'Timer is running' : 'Paused',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacing16),
          TimerControls(
            isRunning: _isRunning,
            onStart: _startTimer,
            onPause: _pauseTimer,
            onReset: _resetTimer,
          ),
        ],
      ),
    );
  }
}
