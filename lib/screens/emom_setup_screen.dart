import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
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

class EmomSetupScreen extends ConsumerStatefulWidget {
  const EmomSetupScreen({super.key});

  @override
  ConsumerState<EmomSetupScreen> createState() => _EmomSetupScreenState();
}

class _EmomSetupScreenState extends ConsumerState<EmomSetupScreen> {
  int _selectedRounds = 1;
  int _selectedMinutes = 1;
  int _selectedSeconds = 0;

  final List<int> _roundsOptions = List<int>.generate(21, (i) => i + 1); // 1-20
  final List<int> _minutesOptions = List<int>.generate(61, (i) => i); // 0-60
  final List<int> _secondsOptions = List<int>.generate(60, (i) => i); // 0-59

  // EMOM timer states
  bool _isTimerMode = false;
  bool _isRunning = false;
  bool _isComplete = false;
  int _currentRound = 1;
  int _remainingSeconds = 0;
  Timer? _timer;
  final AudioPlayer _audioPlayer = AudioPlayer();

  void _resetAll() {
    setState(() {
      _selectedRounds = 1;
      _selectedMinutes = 1;
      _selectedSeconds = 0;
    });
  }

  void _onStartPressed() {
    setState(() {
      _isTimerMode = true;
      _isComplete = false;
      _currentRound = 1;
      _remainingSeconds = _selectedMinutes * 60 + _selectedSeconds;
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
      _remainingSeconds = _selectedMinutes * 60 + _selectedSeconds;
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
        debugPrint('Round $_currentRound finished'); // Debug print
        if (_currentRound < _selectedRounds) {
          _playRoundChangeSound();
          setState(() {
            _currentRound++;
            _remainingSeconds = _selectedMinutes * 60 + _selectedSeconds;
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
        type: 'emom',
        settings: {
          'rounds': _selectedRounds,
          'minutes': _selectedMinutes,
          'seconds': _selectedSeconds,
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
        title: Text('EMOM', style: theme.textTheme.titleLarge),
        backgroundColor: theme.colorScheme.surface,
        actions: [
          IconButton(
            tooltip: 'Save timer',
            icon: const Icon(Icons.bookmark_add),
            onPressed: _showSaveTimerDialog,
          ),
          SavedTimersDropdown(
            type: 'emom',
            onTimerSelected: (timer) {
              setState(() {
                final settings = timer.settings;
                _selectedRounds = settings['rounds'] ?? 1;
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
    final accent = context.workoutColors.emom;

    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Build your EMOM',
            subtitle: 'One focused interval at the top of every minute.',
            icon: Icons.update,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: _formatTime(_selectedMinutes * 60 + _selectedSeconds),
            label: 'TIME PER ROUND',
            supportingText: '$_selectedRounds rounds • stay consistent',
            accentColor: accent,
            icon: Icons.schedule,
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
                      'Repeat each interval\nuntil the final round.',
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
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacing16),
              child: Row(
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
            ),
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerSetupActions(onReset: _resetAll, onStart: _onStartPressed),
        ],
      ),
    );
  }

  Widget _buildTimerView() {
    final timeText = _formatTime(_remainingSeconds);
    final accent = context.workoutColors.emom;

    return AppPageShell(
      scrollable: false,
      framed: false,
      maxWidth: AppTheme.formMaxWidth,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'EMOM in progress',
            subtitle: _isRunning
                ? 'Own this minute, then reset your focus.'
                : 'Paused — resume when ready.',
            icon: _isRunning ? Icons.update : Icons.pause_circle_outline,
          ),
          const SizedBox(height: AppTheme.spacing24),
          TimerDisplay(
            time: timeText,
            label: _isRunning ? 'CURRENT MINUTE' : 'PAUSED',
            supportingText: 'Round $_currentRound of $_selectedRounds',
            accentColor: accent,
            icon: _isRunning ? Icons.play_arrow : Icons.pause,
          ),
          const SizedBox(height: AppTheme.spacing24),
          _buildTimerControls(),
        ],
      ),
    );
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
}
