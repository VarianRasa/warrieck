import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/saved_timer.dart';
import '../providers/saved_timers_provider.dart';
import 'package:uuid/uuid.dart';

class SaveTimerDialog extends ConsumerStatefulWidget {
  final String type;
  final Map<String, dynamic> settings;

  const SaveTimerDialog({
    super.key,
    required this.type,
    required this.settings,
  });

  @override
  ConsumerState<SaveTimerDialog> createState() => _SaveTimerDialogState();
}

class _SaveTimerDialogState extends ConsumerState<SaveTimerDialog> {
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _saveTimer() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final timer = SavedTimer(
      id: const Uuid().v4(),
      name: _nameController.text.trim(),
      type: widget.type,
      settings: widget.settings,
      savedAt: DateTime.now(),
    );

    try {
      await ref.read(savedTimersProvider.notifier).saveTimer(timer);
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan timer: $error')),
        );
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: Icon(
        Icons.bookmark_add,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: const Text('Save Timer', textAlign: TextAlign.center),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Timer Name',
            hintText: 'Enter a name for this timer',
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter a name';
            }
            final normalized = value.trim().toLowerCase();
            final duplicate = ref
                .watch(savedTimersProvider)
                .any(
                  (timer) =>
                      timer.type == widget.type &&
                      timer.name.trim().toLowerCase() == normalized,
                );
            if (duplicate) return 'A timer with this name already exists';
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _saveTimer,
          child: Text(_saving ? 'Menyimpan...' : 'Save'),
        ),
      ],
    );
  }
}
