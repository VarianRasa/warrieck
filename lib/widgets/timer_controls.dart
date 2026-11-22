import 'package:flutter/material.dart';

import '../constants/constants.dart';

/// Shared Material actions for a running timer.
class TimerControls extends StatelessWidget {
  final bool isRunning;
  final bool isComplete;
  final VoidCallback? onStart;
  final VoidCallback? onPause;
  final VoidCallback? onReset;
  final VoidCallback? onFinish;
  final bool canFinish;

  const TimerControls({
    super.key,
    required this.isRunning,
    this.isComplete = false,
    this.onStart,
    this.onPause,
    this.onReset,
    this.onFinish,
    this.canFinish = false,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppTheme.controlGap,
      runSpacing: AppTheme.controlGap,
      children: [
        if (isRunning)
          FilledButton.icon(
            onPressed: onPause,
            icon: const Icon(Icons.pause),
            label: const Text('Pause'),
          )
        else if (!isComplete)
          FilledButton.icon(
            onPressed: onStart,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start'),
          ),
        if (canFinish && !isComplete)
          OutlinedButton.icon(
            onPressed: onFinish,
            icon: const Icon(Icons.flag),
            label: const Text('Finish'),
          ),
        OutlinedButton.icon(
          onPressed: onReset,
          icon: const Icon(Icons.refresh),
          label: const Text('Reset'),
        ),
      ],
    );
  }
}
