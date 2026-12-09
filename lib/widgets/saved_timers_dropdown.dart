import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/saved_timer.dart';
import '../providers/saved_timers_provider.dart';
import 'confirm_dialog.dart';

class SavedTimersDropdown extends ConsumerWidget {
  final String type;
  final Function(SavedTimer) onTimerSelected;

  const SavedTimersDropdown({
    super.key,
    required this.type,
    required this.onTimerSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedTimers = ref.watch(savedTimersProvider);
    final typeTimers = savedTimers
        .where((timer) => timer.type == type)
        .toList();

    if (typeTimers.isEmpty) {
      return const SizedBox.shrink();
    }

    final menuEntries = <_SavedTimerMenuEntry>[];
    for (final timer in typeTimers) {
      menuEntries.add(_SavedTimerMenuEntry.select(timer));
      menuEntries.add(_SavedTimerMenuEntry.edit(timer));
      menuEntries.add(_SavedTimerMenuEntry.delete(timer));
    }

    return PopupMenuButton<_SavedTimerMenuEntry>(
      icon: const Icon(Icons.bookmarks_outlined),
      tooltip: 'Saved timers',
      itemBuilder: (context) => menuEntries
          .map(
            (entry) => PopupMenuItem<_SavedTimerMenuEntry>(
              value: entry,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(entry.icon),
                title: Text(entry.label),
                subtitle: entry.isSelection
                    ? Text(
                        '${_settingsSummary(entry.timer.settings)} • '
                        'Saved on ${entry.timer.savedAt.toString().split('.').first}',
                      )
                    : null,
              ),
            ),
          )
          .toList(),
      onSelected: (entry) async {
        if (entry.isSelection) {
          onTimerSelected(entry.timer);
        } else if (entry.action == _SavedTimerAction.edit) {
          await _showEditDialog(context, ref, entry.timer);
        } else {
          await _deleteTimer(context, ref, entry.timer);
        }
      },
    );
  }

  Future<void> _deleteTimer(
    BuildContext context,
    WidgetRef ref,
    SavedTimer timer,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Timer',
      message: 'Are you sure you want to delete "${timer.name}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed && context.mounted) {
      try {
        await ref.read(savedTimersProvider.notifier).deleteTimer(timer.id);
      } on Object catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus timer: $error')),
          );
        }
      }
    }
  }

  Future<void> _showEditDialog(
    BuildContext context,
    WidgetRef ref,
    SavedTimer timer,
  ) async {
    final nameController = TextEditingController(text: timer.name);
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Timer'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Timer Name',
              hintText: 'Enter a new name for this timer',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a name';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final updatedTimer = timer.copyWith(
                name: nameController.text.trim(),
              );
              try {
                await ref
                    .read(savedTimersProvider.notifier)
                    .updateTimer(updatedTimer);
              } on Object catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('Gagal menyimpan timer: $error')),
                  );
                }
                return;
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    nameController.dispose();
  }
}

class _SavedTimerMenuEntry {
  final SavedTimer timer;
  final _SavedTimerAction? action;

  const _SavedTimerMenuEntry._(this.timer, this.action);

  factory _SavedTimerMenuEntry.select(SavedTimer timer) {
    return _SavedTimerMenuEntry._(timer, null);
  }

  factory _SavedTimerMenuEntry.edit(SavedTimer timer) {
    return _SavedTimerMenuEntry._(timer, _SavedTimerAction.edit);
  }

  factory _SavedTimerMenuEntry.delete(SavedTimer timer) {
    return _SavedTimerMenuEntry._(timer, _SavedTimerAction.delete);
  }

  bool get isSelection => action == null;

  IconData get icon {
    switch (action) {
      case null:
        return Icons.play_arrow;
      case _SavedTimerAction.edit:
        return Icons.edit;
      case _SavedTimerAction.delete:
        return Icons.delete_outline;
    }
  }

  String get label {
    switch (action) {
      case null:
        return timer.name;
      case _SavedTimerAction.edit:
        return 'Edit ${timer.name}';
      case _SavedTimerAction.delete:
        return 'Delete ${timer.name}';
    }
  }
}

enum _SavedTimerAction { edit, delete }

String _settingsSummary(Map<String, dynamic> settings) {
  int value(String key) {
    final raw = settings[key];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  String mmss(String minutesKey, String secondsKey) =>
      '${value(minutesKey).toString().padLeft(2, '0')}:'
      '${value(secondsKey).toString().padLeft(2, '0')}';

  if (settings['noTimeCap'] == true) return 'No time cap';
  if (settings.containsKey('workMinutes') ||
      settings.containsKey('restMinutes')) {
    return '${value('rounds')} rounds • work ${mmss('workMinutes', 'workSeconds')}'
        ' • rest ${mmss('restMinutes', 'restSeconds')}';
  }
  if (settings.containsKey('minutes') || settings.containsKey('seconds')) {
    final rounds = value('rounds');
    return rounds > 1
        ? '${mmss('minutes', 'seconds')} • $rounds rounds'
        : mmss('minutes', 'seconds');
  }
  return 'Timer';
}
