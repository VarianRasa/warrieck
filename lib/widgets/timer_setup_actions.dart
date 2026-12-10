import 'package:flutter/material.dart';

import '../constants/constants.dart';

/// Setup actions in the Neo-Brutal vocabulary: the start action is the wide
/// cyan bar from the Figma studio ("Start Workout"); reset stays a quiet
/// outlined peer with a 2px slate frame.
class TimerSetupActions extends StatelessWidget {
  final VoidCallback onStart;
  final VoidCallback onReset;
  final String startLabel;
  final String resetLabel;

  const TimerSetupActions({
    super.key,
    required this.onStart,
    required this.onReset,
    this.startLabel = 'Start',
    this.resetLabel = 'Reset',
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: onReset,
          icon: const Icon(Icons.refresh),
          label: Text(resetLabel),
        ),
        const SizedBox(width: AppTheme.controlGap),
        Expanded(
          child: FilledButton.icon(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              ),
            ),
            icon: const Icon(Icons.play_arrow),
            label: Text(startLabel),
          ),
        ),
      ],
    );
  }
}
