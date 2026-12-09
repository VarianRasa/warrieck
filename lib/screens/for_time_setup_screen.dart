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
import '../widgets/app_page_shell.dart';
import '../widgets/section_header.dart';
import '../widgets/timer_display.dart';
import '../widgets/timer_setup_actions.dart';
import '../theme/app_theme.dart';

class ForTimeSetupScreen extends ConsumerStatefulWidget {
  const ForTimeSetupScreen({super.key});

  @override
  ConsumerState<ForTimeSetupScreen> createState() => _ForTimeSetupScreenState();
}

class _ForTimeSetupScreenState extends ConsumerState<ForTimeSetupScreen> {
  int _selectedMinutes = 0;
  int _selectedSeconds = 0;
  final List<int> _minutesOptions = List<int>.generate(61, (i) => i);
  final List<int> _secondsOptions = List<int>.generate(60, (i) => i);

  bool _isTimerMode = false;
  bool _isRunning = false;
  bool _isNone = false;
  int _remainingSeconds = 0;
  int _elapsedSeconds = 0;
  Timer? _timer;
  final AudioPlayer _audioPlayer = AudioPlayer();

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
      _remainingSeconds = (_selectedMinutes * 60) + _selectedSeconds;
      _isRunning = false;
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
      });
    }
  }

  void _onStartPressed() {
    setState(() {
      _isTimerMode = true;
      _isRunning = false;
      if (_isNone) {
        _elapsedSeconds = 0;
      } else {
        _remainingSeconds = (_selectedMinutes * 60) + _selectedSeconds;
      }
    });
    _startTimer();
  }

  void _startTimer() {
    if (_isRunning) return;
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isNone) {
        setState(() => _elapsedSeconds++);
      } else {
        if (_remainingSeconds > 0) {
          setState(() => _remainingSeconds--);
        } else {
          timer.cancel();
          _showTimerCompleteDialog();
          setState(() {
            _isRunning = false;
            _isTimerMode = false;
          });
        }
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
      _elapsedSeconds = 0;
      _remainingSeconds = 0;
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _showSaveTimerDialog() {
    showDialog(
      context: context,
      builder: (context) => SaveTimerDialog(
        type: 'for_time',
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
        title: Text('FOR TIME', style: theme.textTheme.titleLarge),
        backgroundColor: theme.colorScheme.surface,
        actions: [
          IconButton(
            tooltip: 'Save timer',
            icon: const Icon(Icons.bookmark_add),
            onPressed: _showSaveTimerDialog,
          ),
          SavedTimersDropdown(
            type: 'for_time',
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
    final accent = context.workoutColors.forTime;
    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Set your FOR TIME',
            subtitle: 'Choose a cap or train without a time limit.',
            icon: Icons.speed,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: '00:00',
            label: _isNone ? 'NO TIME CAP' : 'READY TO TRAIN',
            supportingText: 'Complete the workout as fast as possible',
            accentColor: accent,
            icon: _isNone ? Icons.all_inclusive : Icons.speed,
            prominent: false,
          ),
          const SizedBox(height: AppTheme.spacing16),
          Card.outlined(
            child: CheckboxListTile(
              value: _isNone,
              title: const Text('No time cap'),
              subtitle: const Text('Count up until you choose to stop.'),
              onChanged: (value) => setState(() => _isNone = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
          const SizedBox(height: AppTheme.spacing16),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacing16),
              child: Row(
                children: [
                  Expanded(
                    child: TimePicker(
                      enabled: !_isNone,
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
                      enabled: !_isNone,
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
            ),
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerSetupActions(onReset: _resetTimer, onStart: _onStartPressed),
        ],
      ),
    );
  }

  Widget _buildTimerView() {
    final timeText = _isNone
        ? _formatTime(_elapsedSeconds)
        : _formatTime(_remainingSeconds);
    final accent = context.workoutColors.forTime;
    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'FOR TIME in progress',
            subtitle: _isRunning
                ? 'Find your pace and finish strong.'
                : 'Paused — resume when ready.',
            icon: _isRunning ? Icons.speed : Icons.pause_circle_outline,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: timeText,
            label: _isRunning ? 'GO' : 'PAUSED',
            supportingText: _isNone ? 'Elapsed time' : 'Time remaining',
            accentColor: accent,
            icon: _isRunning ? Icons.play_arrow : Icons.pause,
          ),
          const SizedBox(height: AppTheme.spacing24),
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
