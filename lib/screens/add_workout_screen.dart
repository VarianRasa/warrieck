import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../widgets/app_markdown.dart';
import '../providers/workout_provider.dart';
import '../constants/constants.dart';
import '../models/workout.dart';
import '../models/exercise.dart';
import '../models/workout_validation.dart';
import 'package:uuid/uuid.dart';
import '../screens/add_exercise_screen.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import '../widgets/app_page_shell.dart';

// Utility class untuk mapping icon names
class IconsMap {
  static IconData get(String iconName) {
    switch (iconName) {
      case 'fitness_center':
        return Icons.fitness_center;
      case 'directions_run':
        return Icons.directions_run;
      case 'self_improvement':
        return Icons.self_improvement;
      case 'sports_martial_arts':
        return Icons.sports_martial_arts;
      case 'sports_kabaddi':
        return Icons.sports_kabaddi;
      case 'pool':
        return Icons.pool;
      case 'sports_soccer':
        return Icons.sports_soccer;
      case 'sports_handball':
        return Icons.sports_handball;
      default:
        return Icons.fitness_center;
    }
  }
}

class AddWorkoutScreen extends ConsumerStatefulWidget {
  final Workout? workoutToEdit; // Optional workout to edit

  const AddWorkoutScreen({super.key, this.workoutToEdit});

  @override
  ConsumerState<AddWorkoutScreen> createState() => _AddWorkoutScreenState();
}

class _AddWorkoutScreenState extends ConsumerState<AddWorkoutScreen> {
  final _formKey = GlobalKey<FormState>();
  WorkoutType? _workoutType; // Update type to WorkoutType enum
  // Definisi tipe workout yang konsisten dengan enum WorkoutType
  final List<WorkoutType> _workoutTypes = [
    WorkoutType.amrap,
    WorkoutType.forTime,
    WorkoutType.tabata,
    WorkoutType.emom,
  ];
  List<Exercise> _exercises = [];

  // Controllers for text fields
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _durationController = TextEditingController(
    text: '600',
  );
  final TextEditingController _transitionTimeController = TextEditingController(
    text: '0',
  );

  // Tambahkan controller untuk rest time
  final TextEditingController _restBetweenExerciseController =
      TextEditingController(
        text: '30', // Default 30 seconds
      );

  // Custom icon and color
  String _selectedIconName = 'fitness_center';
  Color _selectedColor = const Color(0xFF2196F3); // Default blue

  // Advanced timer options
  bool _useCustomTimerSettings = false;
  final TextEditingController _roundsController = TextEditingController(
    text: '1',
  );
  final TextEditingController _workTimeController = TextEditingController(
    text: '20',
  );
  final TextEditingController _restTimeController = TextEditingController(
    text: '10',
  );
  final TextEditingController _intervalTimeController = TextEditingController(
    text: '60',
  );

  bool _saving = false;
  bool _allowPop = false;
  late String _initialSnapshot;

  // Workout category
  WorkoutCategory _selectedCategory = WorkoutCategory.custom;
  final List<Map<String, dynamic>> _categories = [
    {
      'name': 'Strength',
      'value': WorkoutCategory.strength,
      'icon': Icons.fitness_center,
    },
    {
      'name': 'Cardio',
      'value': WorkoutCategory.cardio,
      'icon': Icons.directions_run,
    },
    {'name': 'HIIT', 'value': WorkoutCategory.hiit, 'icon': Icons.timer},
    {
      'name': 'Mobility',
      'value': WorkoutCategory.mobility,
      'icon': Icons.accessibility_new,
    },
    {
      'name': 'Endurance',
      'value': WorkoutCategory.endurance,
      'icon': Icons.loop,
    },
    {
      'name': 'Flexibility',
      'value': WorkoutCategory.flexibility,
      'icon': Icons.self_improvement,
    },
    {
      'name': 'Recovery',
      'value': WorkoutCategory.recovery,
      'icon': Icons.healing,
    },
    {'name': 'Custom', 'value': WorkoutCategory.custom, 'icon': Icons.category},
  ];

  // Daftar icon yang tersedia
  final List<String> _availableIcons = [
    'fitness_center',
    'directions_run',
    'self_improvement',
    'sports_martial_arts',
    'sports_kabaddi',
    'pool',
    'sports_soccer',
    'sports_handball',
  ];

  @override
  void initState() {
    super.initState();
    // If editing an existing workout, populate the fields
    if (widget.workoutToEdit != null) {
      final workout = widget.workoutToEdit!;
      _nameController.text = workout.name;
      _descriptionController.text = widget.workoutToEdit!.description;
      // Replace enum-to-string conversion with consistent mapping
      _workoutType = workout.type;
      _exercises = List.from(workout.exercises);
      _useCustomTimerSettings =
          workout.type == WorkoutType.tabata ||
          workout.type == WorkoutType.emom;
      _durationController.text = workout.duration.toString();
      _roundsController.text = workout.rounds.toString();
      _workTimeController.text = workout.workTime.toString();
      _restTimeController.text = workout.restTime.toString();
      _intervalTimeController.text = workout.intervalTime.toString();

      // Load custom icon and color
      _selectedIconName = workout.iconName;
      _selectedColor = Color(workout.colorValue);

      // Load category and every timing field, including fields hidden for a mode.
      _selectedCategory = workout.category;
      _transitionTimeController.text = workout.transitionTime.toString();
      _restBetweenExerciseController.text = workout.restBetweenExercise
          .toString();
    }

    // Add listener to description controller for live preview
    _descriptionController.addListener(_onDescriptionChanged);
    _initialSnapshot = _snapshot();
  }

  String _snapshot() {
    return <String>[
      _nameController.text,
      _descriptionController.text,
      _workoutType?.name ?? '',
      _selectedCategory.name,
      _selectedIconName,
      _selectedColor.toARGB32().toString(),
      _useCustomTimerSettings.toString(),
      _durationController.text,
      _transitionTimeController.text,
      _restBetweenExerciseController.text,
      _roundsController.text,
      _workTimeController.text,
      _restTimeController.text,
      _intervalTimeController.text,
      _exercises.map((exercise) => exercise.toJson().toString()).join('|'),
    ].join('\n');
  }

  bool get _hasUnsavedChanges => _snapshot() != _initialSnapshot;

  void _onDescriptionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _descriptionController.removeListener(_onDescriptionChanged);
    _nameController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    _transitionTimeController.dispose();
    _restBetweenExerciseController.dispose();
    _roundsController.dispose();
    _workTimeController.dispose();
    _restTimeController.dispose();
    _intervalTimeController.dispose();
    super.dispose();
  }

  void _editExercise(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddExerciseScreen(
          initialExercise: _exercises[index],
          onSave: (updatedExercise) {
            setState(() {
              _exercises[index] = updatedExercise;
            });
          },
        ),
      ),
    );
  }

  void _removeExercise(int index) {
    final removed = _exercises[index];
    setState(() {
      _exercises.removeAt(index);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${removed.name} dihapus'),
        action: SnackBarAction(
          label: 'URUNGKAN',
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final at = index.clamp(0, _exercises.length);
              _exercises.insert(at, removed);
            });
          },
        ),
      ),
    );
  }

  void _moveExercise(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _exercises.length) return;
    setState(() {
      final exercise = _exercises.removeAt(index);
      _exercises.insert(target, exercise);
    });
  }

  String _workoutTypeLabel(WorkoutType type) {
    return switch (type) {
      WorkoutType.amrap => 'AMRAP',
      WorkoutType.forTime => 'FOR TIME',
      WorkoutType.tabata => 'TABATA',
      WorkoutType.emom => 'EMOM',
    };
  }

  void _onWorkoutTypeChanged(WorkoutType? value) {
    setState(() {
      _workoutType = value;

      // Auto-enable and lock advanced timer for TABATA/EMOM
      if (value == WorkoutType.tabata || value == WorkoutType.emom) {
        _useCustomTimerSettings = true;
      }
    });
  }

  Widget _buildRestBetweenExercise() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rest Between Exercises (seconds)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: AppTheme.spacing8),
        TextFormField(
          controller: _restBetweenExerciseController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 30'),
          validator: (value) => WorkoutValidator.integerField(
            value,
            label: 'Rest time',
            minimum: 0,
          ),
        ),
      ],
    );
  }

  Widget _buildNumberInputField({
    required TextEditingController controller,
    required String label,
    int minimum = 0,
    int? maximum,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.number,
      validator: (value) => WorkoutValidator.integerField(
        value,
        label: label,
        minimum: minimum,
        maximum: maximum,
      ),
    );
  }

  Widget _buildTimerSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Advanced Timer Options',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Spacer(),
            Switch(
              value: _useCustomTimerSettings,
              onChanged:
                  (_workoutType == WorkoutType.tabata ||
                      _workoutType == WorkoutType.emom)
                  ? null // Disable switch for TABATA/EMOM
                  : (value) {
                      setState(() {
                        _useCustomTimerSettings = value;
                      });
                    },
            ),
          ],
        ),

        if (_workoutType == WorkoutType.amrap ||
            _workoutType == WorkoutType.forTime) ...[
          const SizedBox(height: 16),
          _buildNumberInputField(
            controller: _durationController,
            label: _workoutType == WorkoutType.amrap
                ? 'Time Limit (seconds)'
                : 'Time Cap (seconds, 0 = no cap)',
            minimum: _workoutType == WorkoutType.amrap ? 1 : 0,
            maximum: 86400,
          ),
        ],

        if (_useCustomTimerSettings) ...[
          const SizedBox(height: 16),
          // TABATA Settings
          if (_workoutType == WorkoutType.tabata) ...[
            _buildNumberInputField(
              controller: _workTimeController,
              label: 'Work Time (seconds)',
              minimum: 1,
              maximum: 3600,
            ),
            const SizedBox(height: 16),
            _buildNumberInputField(
              controller: _restTimeController,
              label: 'Rest Time (seconds)',
              minimum: 1,
              maximum: 3600,
            ),
            const SizedBox(height: 16),
            _buildNumberInputField(
              controller: _roundsController,
              label: 'Number of Rounds',
              minimum: 1,
              maximum: 999,
            ),
          ],

          // EMOM Settings
          if (_workoutType == WorkoutType.emom) ...[
            _buildNumberInputField(
              controller: _intervalTimeController,
              label: 'Interval Time (seconds)',
              minimum: 1,
              maximum: 3600,
            ),
            const SizedBox(height: 16),
            _buildNumberInputField(
              controller: _roundsController,
              label: 'Number of Rounds',
              minimum: 1,
              maximum: 999,
            ),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= AppTheme.breakpointExpanded;
    final isTablet = screenWidth > 600 && screenWidth <= 1200;
    final textTheme = Theme.of(context).textTheme;
    final padding = isDesktop
        ? AppTheme.pagePaddingExpanded
        : (isTablet ? AppTheme.pagePaddingMedium : AppTheme.pagePaddingCompact);

    // The form is populated once in initState. Refilling it here would wipe
    // edits whenever the name field happened to be cleared.
    return PopScope(
      canPop: _allowPop || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final discard = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Buang perubahan?'),
            content: const Text('Perubahan yang belum disimpan akan hilang.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Tetap di sini'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Buang'),
              ),
            ],
          ),
        );
        if (discard == true && mounted) {
          setState(() => _allowPop = true);
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.workoutToEdit == null
                ? 'Add Workout Routine'
                : 'Edit Workout Routine',
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 0,
        ),
        body: AppPageShell(
          maxWidth: AppTheme.formMaxWidth,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Workout Type',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: isDesktop ? 20 : (isTablet ? 16 : 16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<WorkoutType>(
                        initialValue: _workoutType,
                        decoration: const InputDecoration(),
                        items: _workoutTypes.map((WorkoutType type) {
                          return DropdownMenuItem<WorkoutType>(
                            value: type,
                            child: Text(
                              _workoutTypeLabel(type),
                              style: textTheme.bodyLarge,
                            ),
                          );
                        }).toList(),
                        onChanged: _onWorkoutTypeChanged,
                        validator: (value) {
                          if (value == null) {
                            return 'Please select a workout type';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Icon selection button
                    Expanded(
                      flex: 1,
                      child: Semantics(
                        button: true,
                        label: 'Choose workout icon',
                        child: OutlinedButton(
                          onPressed: () => _showIconPicker(context),
                          child: Icon(
                            IconsMap.get(_selectedIconName),
                            color: _selectedColor,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: padding),
                Text(
                  'Workout Category',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: isDesktop ? 20 : (isTablet ? 16 : 16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                // Category selection
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((category) {
                      final value = category['value'] as WorkoutCategory;
                      return Padding(
                        padding: const EdgeInsets.only(
                          right: AppTheme.spacing8,
                        ),
                        child: ChoiceChip(
                          avatar: Icon(category['icon'] as IconData),
                          label: Text(category['name'] as String),
                          selected: _selectedCategory == value,
                          onSelected: (_) {
                            setState(() => _selectedCategory = value);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                SizedBox(height: padding),
                Text(
                  'Workout Details',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: isDesktop ? 20 : (isTablet ? 16 : 16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Workout Name'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a workout name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        helperText:
                            'Supports basic formatting: **bold**, *italic*, - bullet points',
                      ),
                      maxLines: 5,
                      maxLength: 2000,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a description';
                        }
                        return null;
                      },
                    ),
                    if (_descriptionController.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Preview:',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildPreviewSection(),
                    ],
                  ],
                ),
                SizedBox(height: padding),

                _buildTimerSettings(),

                // Rest/Transition Settings
                Text(
                  'Timing Between Exercises',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: isDesktop ? 20 : (isTablet ? 16 : 16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppTheme.spacing16),
                _buildNumberInputField(
                  controller: _transitionTimeController,
                  label: 'Transition Time (seconds)',
                  minimum: 0,
                ),
                const SizedBox(height: AppTheme.spacing16),
                _buildRestBetweenExercise(),
                SizedBox(height: padding),

                Text(
                  'Exercises',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: isDesktop ? 20 : (isTablet ? 16 : 16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppTheme.spacing12,
                  runSpacing: AppTheme.spacing8,
                  children: [
                    Text('Exercises', style: textTheme.titleMedium),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AddExerciseScreen(
                              onSave: (exercise) {
                                setState(() {
                                  _exercises.add(exercise);
                                });
                              },
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Exercise'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Conditional rendering for exercises
                _buildExerciseList(),
                const SizedBox(height: 48),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _saveWorkout,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            widget.workoutToEdit == null
                                ? 'Save Workout'
                                : 'Save Changes',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveWorkout() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_exercises.isEmpty) {
      _showValidationError('Please add at least one exercise');
      return;
    }

    final parsedValues = <String, int?>{
      'duration': int.tryParse(_durationController.text),
      'rounds': int.tryParse(_roundsController.text),
      'workTime': int.tryParse(_workTimeController.text),
      'restTime': int.tryParse(_restTimeController.text),
      'intervalTime': int.tryParse(_intervalTimeController.text),
      'transitionTime': int.tryParse(_transitionTimeController.text),
      'restBetweenExercise': int.tryParse(_restBetweenExerciseController.text),
    };
    if (parsedValues.values.any((value) => value == null)) {
      _showValidationError('Please enter valid timing values.');
      return;
    }

    final workout = Workout(
      id: widget.workoutToEdit?.id ?? const Uuid().v4(),
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      type: _workoutType!,
      exercises: List<Exercise>.from(_exercises),
      duration: parsedValues['duration']!,
      rounds: parsedValues['rounds']!,
      workTime: parsedValues['workTime']!,
      restTime: parsedValues['restTime']!,
      intervalTime: parsedValues['intervalTime']!,
      iconName: _selectedIconName,
      colorValue: _selectedColor.toARGB32(),
      category: _selectedCategory,
      transitionTime: parsedValues['transitionTime']!,
      restBetweenExercise: parsedValues['restBetweenExercise']!,
    );

    setState(() => _saving = true);
    try {
      WorkoutValidator.validateWorkout(workout);
      final notifier = ref.read(workoutProvider.notifier);
      if (widget.workoutToEdit == null) {
        await notifier.addWorkout(workout);
      } else {
        await notifier.updateWorkout(workout);
      }
    } on WorkoutValidationException catch (error) {
      if (mounted) setState(() => _saving = false);
      _showValidationError(error.message);
      return;
    } on Object catch (error) {
      if (mounted) setState(() => _saving = false);
      _showValidationError('Workout gagal disimpan: $error');
      return;
    }

    if (!mounted) return;
    setState(() {
      _saving = false;
      _allowPop = true;
    });
    Navigator.pop(context);
  }

  void _showValidationError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showIconPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pilih Icon'),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 8,
            children: _availableIcons.map((icon) {
              return ChoiceChip(
                label: Icon(IconsMap.get(icon), color: _selectedColor),
                selected: _selectedIconName == icon,
                onSelected: (selected) {
                  setState(() => _selectedIconName = icon);
                  Navigator.pop(context);
                  _showColorPicker(context);
                },
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('BATAL'),
          ),
        ],
      ),
    );
  }

  void _showColorPicker(BuildContext context) async {
    // Keep the pending color local to the dialog so BATAL truly cancels;
    // committing on every preview change used to make cancel a no-op.
    var pendingColor = _selectedColor;
    final Color? pickedColor = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Pilih Warna'),
          content: SingleChildScrollView(
            child: ColorPicker(
              color: pendingColor,
              onColorChanged: (color) =>
                  setDialogState(() => pendingColor = color),
              pickersEnabled: const {
                ColorPickerType.both: true,
                ColorPickerType.primary: true,
                ColorPickerType.accent: true,
                ColorPickerType.custom: true,
              },
              showMaterialName: true,
              enableShadesSelection: true,
            ),
          ),
          actions: [
            TextButton(
              child: const Text('BATAL'),
              onPressed: () => Navigator.pop(context),
            ),
            TextButton(
              child: const Text('PILIH'),
              onPressed: () => Navigator.pop(context, pendingColor),
            ),
          ],
        ),
      ),
    );

    if (pickedColor != null && mounted) {
      setState(() => _selectedColor = pickedColor);
    }
  }

  String _formatSeconds(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final remainder = seconds % 60;
    return remainder == 0
        ? '${seconds ~/ 60}m'
        : '${seconds ~/ 60}m ${remainder}s';
  }

  Widget _buildExerciseList() {
    return Column(
      children: [
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _exercises.length,
          itemBuilder: (context, index) {
            final exercise = _exercises[index];
            return Card.outlined(
              margin: const EdgeInsets.symmetric(vertical: AppTheme.spacing8),
              child: ListTile(
                title: Text(
                  exercise.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  exercise.isTimed
                      ? exercise.sets > 1
                            ? '${exercise.sets} sets • ${_formatSeconds(exercise.duration)}'
                            : _formatSeconds(exercise.duration)
                      : '${exercise.sets} sets • ${exercise.reps} reps',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Pindah ke atas',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: const Icon(Icons.arrow_upward, size: 18),
                      onPressed: index == 0
                          ? null
                          : () => _moveExercise(index, -1),
                    ),
                    IconButton(
                      tooltip: 'Pindah ke bawah',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: const Icon(Icons.arrow_downward, size: 18),
                      onPressed: index == _exercises.length - 1
                          ? null
                          : () => _moveExercise(index, 1),
                    ),
                    IconButton(
                      tooltip: 'Edit exercise',
                      icon: Icon(
                        Icons.edit,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      onPressed: () => _editExercise(index),
                    ),
                    IconButton(
                      tooltip: 'Delete exercise',
                      icon: Icon(
                        Icons.delete,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => _removeExercise(index),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (_exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No exercises added yet',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPreviewSection() {
    return SizedBox(
      width: double.infinity,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: AppTheme.spacing16),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacing16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Preview',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (_nameController.text.isNotEmpty) ...[
                Text(
                  _nameController.text,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else ...[
                Text(
                  'Workout Name',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              MarkdownBody(
                data: _descriptionController.text.isNotEmpty
                    ? _descriptionController.text
                    : 'Workout description will appear here',
                styleSheet: appMarkdownStyleSheet(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
