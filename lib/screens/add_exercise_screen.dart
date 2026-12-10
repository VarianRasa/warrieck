import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/exercise.dart';
import '../models/workout_validation.dart';
import 'package:uuid/uuid.dart';
import '../constants/constants.dart';
import '../widgets/app_page_shell.dart';

class AddExerciseScreen extends ConsumerStatefulWidget {
  final Exercise? initialExercise;
  final Function(Exercise) onSave;

  const AddExerciseScreen({
    super.key,
    this.initialExercise,
    required this.onSave,
  });

  @override
  ConsumerState<AddExerciseScreen> createState() => _AddExerciseScreenState();
}

class _AddExerciseScreenState extends ConsumerState<AddExerciseScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late bool _isTimed;
  late final TextEditingController _repsController;
  late final TextEditingController _setsController;
  late final TextEditingController _durationController;

  @override
  void initState() {
    super.initState();
    final exercise = widget.initialExercise;
    _nameController = TextEditingController(text: exercise?.name ?? '');
    _descriptionController = TextEditingController(
      text: exercise?.description ?? '',
    );
    _isTimed = exercise?.isTimed ?? false;
    _repsController = TextEditingController(text: '${exercise?.reps ?? 0}');
    _setsController = TextEditingController(text: '${exercise?.sets ?? 1}');
    _durationController = TextEditingController(
      text: '${exercise?.duration ?? 0}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _repsController.dispose();
    _setsController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _saveExercise() {
    if (!_formKey.currentState!.validate()) return;

    try {
      // Hidden fields keep whatever text they last held (possibly empty or
      // non-numeric), so only the fields visible for the selected kind are
      // parsed; the others fall back to their neutral defaults. Parsing
      // must never happen outside this try — a FormatException here used
      // to crash the screen when toggling to a timed exercise.
      final exercise = Exercise(
        id: widget.initialExercise?.id ?? const Uuid().v4(),
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        isTimed: _isTimed,
        reps: _isTimed ? 0 : int.parse(_repsController.text.trim()),
        sets: _isTimed ? 1 : int.parse(_setsController.text.trim()),
        duration: _isTimed ? int.parse(_durationController.text.trim()) : 0,
      );
      WorkoutValidator.validateExercise(exercise);
      widget.onSave(exercise);
      Navigator.pop(context);
    } on WorkoutValidationException catch (error) {
      _showValidationError(error.message);
    } on FormatException {
      _showValidationError('Please enter valid numeric values.');
    }
  }

  void _showValidationError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return NeoScaffold(
      title: widget.initialExercise == null ? 'Add Exercise' : 'Edit Exercise',
      subtitle: 'Name the movement and set its reps, sets, or duration.',
      showBackButton: true,
      actions: [
        NeoPrimaryButton(
          onPressed: _saveExercise,
          icon: Icons.add,
          label: 'Add Exercise',
        ),
        const SizedBox(width: AppTheme.spacing8),
      ],
      body: AppPageShell(
        maxWidth: AppTheme.formMaxWidth,
        child: Form(
          key: _formKey,
          child: NeoPanel(
            padding: const EdgeInsets.all(AppTheme.spacing24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Exercise Name'),
                  style: theme.textTheme.bodyLarge,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter an exercise name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppTheme.spacing16),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(labelText: 'Description'),
                  style: theme.textTheme.bodyLarge,
                  maxLines: 3,
                ),
                const SizedBox(height: AppTheme.spacing24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Timed Exercise'),
                  subtitle: const Text(
                    'Count seconds instead of reps for this movement.',
                  ),
                  value: _isTimed,
                  onChanged: (bool value) {
                    setState(() {
                      _isTimed = value;
                    });
                  },
                ),
                const SizedBox(height: AppTheme.spacing16),
                if (!_isTimed) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _repsController,
                          decoration: const InputDecoration(labelText: 'Reps'),
                          keyboardType: TextInputType.number,
                          validator: (value) => WorkoutValidator.integerField(
                            value,
                            label: 'Reps',
                            minimum: 1,
                            maximum: 9999,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTheme.spacing16),
                      Expanded(
                        child: TextFormField(
                          controller: _setsController,
                          decoration: const InputDecoration(labelText: 'Sets'),
                          keyboardType: TextInputType.number,
                          validator: (value) => WorkoutValidator.integerField(
                            value,
                            label: 'Sets',
                            minimum: 1,
                            maximum: 999,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  TextFormField(
                    controller: _durationController,
                    decoration: const InputDecoration(
                      labelText: 'Duration (seconds)',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) => WorkoutValidator.integerField(
                      value,
                      label: 'Duration',
                      minimum: 1,
                      maximum: 86400,
                    ),
                  ),
                ],
                const SizedBox(height: AppTheme.spacing24),
                SizedBox(
                  width: double.infinity,
                  child: NeoPrimaryButton(
                    onPressed: _saveExercise,
                    icon: Icons.add,
                    label: 'Add Exercise',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
