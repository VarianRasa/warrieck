import 'package:flutter/material.dart';

import '../constants/constants.dart';

/// Shared actions for a running timer, in the reference vocabulary: one
/// dominant ink action (the black pill/circle), quieter outlined peers.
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
    final primaryStyle = FilledButton.styleFrom(
      minimumSize: const Size(64, 64),
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacing24),
      shape: const CircleBorder(),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppTheme.controlGap,
      runSpacing: AppTheme.controlGap,
      children: [
        if (isRunning)
          FilledButton.icon(
            onPressed: onPause,
            style: primaryStyle,
            icon: const Icon(Icons.pause, size: 28),
            label: const Text('Pause'),
          )
        else if (!isComplete)
          FilledButton.icon(
            onPressed: onStart,
            style: primaryStyle,
            icon: const Icon(Icons.play_arrow, size: 28),
            label: const Text('Start'),
          ),
        if (canFinish && !isComplete)
          OutlinedButton.icon(
            onPressed: onFinish,
            icon: const Icon(Icons.flag_outlined),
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
