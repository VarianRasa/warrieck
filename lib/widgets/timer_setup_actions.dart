import 'package:flutter/material.dart';

import '../constants/constants.dart';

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
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppTheme.controlGap,
      runSpacing: AppTheme.controlGap,
      children: [
        OutlinedButton.icon(
          onPressed: onReset,
          icon: const Icon(Icons.refresh),
          label: Text(resetLabel),
        ),
        FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow),
          label: Text(startLabel),
        ),
      ],
    );
  }
}
