import 'package:flutter/material.dart';

/// The result selected from a completed timer dialog.
enum TimerCompletionAction { restart, complete }

/// Shows the shared completion dialog used by timer setup screens.
Future<TimerCompletionAction?> showTimerCompletionDialog(
  BuildContext context, {
  String title = 'Timer Selesai!',
  String message = 'Kerja bagus! Mau ulangi timer atau selesai?',
}) {
  return showDialog<TimerCompletionAction>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final colorScheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        icon: Icon(
          Icons.check_circle_rounded,
          color: colorScheme.primary,
          size: 48,
        ),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(dialogContext).pop(TimerCompletionAction.restart),
            icon: const Icon(Icons.refresh),
            label: const Text('Restart'),
          ),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(dialogContext).pop(TimerCompletionAction.complete),
            icon: const Icon(Icons.flag),
            label: const Text('Complete'),
          ),
        ],
      );
    },
  );
}
