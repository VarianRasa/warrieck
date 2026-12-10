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
import '../theme/app_theme.dart';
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
            Flexible(
              child: Text(
                'Advanced Timer Options',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEditing = widget.workoutToEdit != null;
    final saveLabel = isEditing ? 'Save Changes' : 'Save Workout';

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
      child: NeoScaffold(
        title: isEditing ? 'Edit Workout Routine' : 'Add Workout Routine',
        subtitle:
            'Build a custom interval template with exercise sequencing and rest timing.',
        showBackButton: true,
        actions: [
          NeoPrimaryButton(
            onPressed: _saving ? null : _saveWorkout,
            label: _saving ? 'Saving...' : saveLabel,
          ),
          const SizedBox(width: AppTheme.spacing8),
        ],
        body: AppPageShell(
          maxWidth: AppTheme.pageMaxWidth,
          child: Form(
            key: _formKey,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final left = _buildClassificationCard(theme, scheme);
                final details = _buildDetailsCard(theme, scheme);
                final timing = _buildTimingCard(theme, scheme);
                final exercises = _buildExercisesCard(theme, scheme);
                if (constraints.maxWidth < 900) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      left,
                      const SizedBox(height: AppTheme.spacing24),
                      details,
                      const SizedBox(height: AppTheme.spacing24),
                      timing,
                      const SizedBox(height: AppTheme.spacing24),
                      exercises,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          left,
                          const SizedBox(height: AppTheme.spacing24),
                          details,
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTheme.spacing24),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          timing,
                          const SizedBox(height: AppTheme.spacing24),
                          exercises,
                        ],
                      ),
                    ),
                  ],
                );
              },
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

  /// Left-top card of the Figma frame: workout type as segmented squares
  /// (active = deep cyan) and category chips, plus the icon/color picker.
  Widget _buildClassificationCard(ThemeData theme, ColorScheme scheme) {
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Type',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacing12),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 520;
              final segments = <Widget>[
                for (final type in _workoutTypes)
                  _typeSegment(type, theme, scheme),
              ];
              final row = Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: scheme.outlineVariant,
                    width: AppTheme.borderWidth,
                  ),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < segments.length; i++) ...[
                      Expanded(child: segments[i]),
                      if (i < segments.length - 1)
                        Container(
                          width: AppTheme.borderWidth,
                          height: 40,
                          color: scheme.outlineVariant,
                        ),
                    ],
                  ],
                ),
              );
              final iconButton = Semantics(
                button: true,
                label: 'Choose workout icon',
                child: OutlinedButton.icon(
                  onPressed: () => _showIconPicker(context),
                  icon: Icon(
                    IconsMap.get(_selectedIconName),
                    color: _selectedColor,
                    size: 20,
                  ),
                  label: const Text('Icon & Color'),
                ),
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    row,
                    const SizedBox(height: AppTheme.spacing12),
                    iconButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: row),
                  const SizedBox(width: AppTheme.spacing12),
                  iconButton,
                ],
              );
            },
          ),
          // Hidden dropdown keeps the original validator semantics: the
          // segmented control writes _workoutType directly, so validation
          // only ever flags a genuinely unselected type.
          Opacity(
            opacity: 0,
            child: SizedBox(
              height: 0,
              child: DropdownButtonFormField<WorkoutType>(
                initialValue: _workoutType,
                decoration: const InputDecoration(),
                items: _workoutTypes.map((WorkoutType type) {
                  return DropdownMenuItem<WorkoutType>(
                    value: type,
                    child: Text(_workoutTypeLabel(type)),
                  );
                }).toList(),
                onChanged: _onWorkoutTypeChanged,
                validator: (value) {
                  if (value == null) return 'Please select a workout type';
                  return null;
                },
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacing24),
          Text(
            'Workout Category',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacing12),
          Wrap(
            spacing: AppTheme.spacing8,
            runSpacing: AppTheme.spacing8,
            children: _categories.map((category) {
              final value = category['value'] as WorkoutCategory;
              return ChoiceChip(
                avatar: Icon(category['icon'] as IconData, size: 16),
                label: Text(category['name'] as String),
                selected: _selectedCategory == value,
                onSelected: (_) {
                  setState(() => _selectedCategory = value);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _typeSegment(WorkoutType type, ThemeData theme, ColorScheme scheme) {
    final isActive = _workoutType == type;
    final accent = context.workoutColors.colorFor(type.name);
    return Semantics(
      button: true,
      selected: isActive,
      child: InkWell(
        onTap: () => _onWorkoutTypeChanged(type),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive ? scheme.primaryContainer : Colors.transparent,
          ),
          child: Text(
            _workoutTypeLabel(type),
            style: theme.textTheme.labelMedium?.copyWith(
              color: isActive ? scheme.onPrimaryContainer : accent,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }

  /// Left-bottom card: name and description with character counters and
  /// markdown hint, plus the live preview when text exists.
  Widget _buildDetailsCard(ThemeData theme, ColorScheme scheme) {
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Details',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTheme.spacing16),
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
          const SizedBox(height: AppTheme.spacing12),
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
            const SizedBox(height: AppTheme.spacing16),
            Text(
              'Preview:',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppTheme.spacing4),
            _buildPreviewSection(),
          ],
        ],
      ),
    );
  }

  /// Right-top card: transition/rest timing plus the advanced timer
  /// options switch and its fields (labels preserved for validation).
  Widget _buildTimingCard(ThemeData theme, ColorScheme scheme) {
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Timing & Pacing',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'ADVANCED',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.secondary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildTransitionField()),
              const SizedBox(width: AppTheme.spacing12),
              Expanded(child: _buildRestBetweenExercise()),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppTheme.spacing12),
          _buildTimerSettings(),
        ],
      ),
    );
  }

  Widget _buildTransitionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Transition (sec)',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppTheme.spacing8),
        TextFormField(
          controller: _transitionTimeController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 5'),
          validator: (value) => WorkoutValidator.integerField(
            value,
            label: 'Transition Time (seconds)',
            minimum: 0,
          ),
        ),
      ],
    );
  }

  /// Right-bottom card: exercises header with Add Exercise, then the list.
  Widget _buildExercisesCard(ThemeData theme, ColorScheme scheme) {
    return NeoPanel(
      padding: const EdgeInsets.all(AppTheme.spacing24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Exercises',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AddExerciseScreen(
                        onSave: (exercise) {
                          setState(() => _exercises.add(exercise));
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Exercise'),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spacing16),
          _buildExerciseList(),
        ],
      ),
    );
  }

  Widget _buildExerciseList() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _exercises.length,
          itemBuilder: (context, index) {
            final exercise = _exercises[index];
            final meta = exercise.isTimed
                ? (exercise.sets > 1
                      ? '${exercise.sets} SETS • ${_formatSeconds(exercise.duration).toUpperCase()}'
                      : _formatSeconds(exercise.duration).toUpperCase())
                : '${exercise.sets} SETS • ${exercise.reps} REPS';
            return Container(
              margin: const EdgeInsets.only(bottom: AppTheme.spacing12),
              padding: const EdgeInsets.all(AppTheme.spacing16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                border: Border.all(
                  color: scheme.outlineVariant,
                  width: AppTheme.borderWidth,
                ),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: AppTheme.spacing4),
                        Text(
                          meta,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Pindah ke atas',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_upward, size: 18),
                    onPressed: index == 0
                        ? null
                        : () => _moveExercise(index, -1),
                  ),
                  IconButton(
                    tooltip: 'Pindah ke bawah',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_downward, size: 18),
                    onPressed: index == _exercises.length - 1
                        ? null
                        : () => _moveExercise(index, 1),
                  ),
                  IconButton(
                    tooltip: 'Edit exercise',
                    icon: Icon(
                      Icons.edit,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => _editExercise(index),
                  ),
                  IconButton(
                    tooltip: 'Delete exercise',
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: scheme.error,
                    ),
                    onPressed: () => _removeExercise(index),
                  ),
                ],
              ),
            );
          },
        ),
        if (_exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppTheme.spacing8),
            child: Text(
              'No exercises added yet',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _buildPreviewSection() {
    return SizedBox(
      width: double.infinity,
      child: NeoPanel(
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
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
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
    );
  }
}
