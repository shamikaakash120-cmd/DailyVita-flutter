import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/exercise_library.dart';
import '../../../core/utils/units_formatter.dart';
import '../../../core/validators/form_validators.dart';
import '../../../core/widgets/vita_button.dart';
import '../../../core/widgets/vita_text_field.dart';
import '../../../domain/exercise_type.dart';
import '../../../providers/app_providers.dart';
import '../workout_form_view_model.dart';

IconData iconForExerciseType(ExerciseType type) {
  return switch (type) {
    ExerciseType.strength => Icons.fitness_center,
    ExerciseType.bodyweight => Icons.accessibility_new,
    ExerciseType.distance => Icons.directions_run,
    ExerciseType.timed => Icons.timer_outlined,
  };
}

/// Adaptive modal bottom sheet for adding or editing any [ExerciseDraft].
class ExerciseEditorSheet extends ConsumerStatefulWidget {
  const ExerciseEditorSheet({super.key, this.initial});

  final ExerciseDraft? initial;

  @override
  ConsumerState<ExerciseEditorSheet> createState() =>
      _ExerciseEditorSheetState();
}

class _ExerciseEditorSheetState extends ConsumerState<ExerciseEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _setsController;
  late final TextEditingController _repsController;
  late final TextEditingController _weightController;
  late final TextEditingController _addedWeightController;
  late final TextEditingController _distanceController;
  late final TextEditingController _durationController;
  late final TextEditingController _holdCountController;
  late final TextEditingController _holdSecondsController;
  late final TextEditingController _librarySearchController;

  late ExerciseType _type;
  late WeightUnit _weightUnit;
  late DistanceUnit _distanceUnit;
  bool _submitted = false;
  bool _showLibrary = false;

  @override
  void initState() {
    super.initState();
    final units = ref.read(unitsProvider);
    _weightUnit = units.weightUnit;
    _distanceUnit = units.distanceUnit;
    final initial = widget.initial;
    _type = initial?.exerciseType ?? ExerciseType.strength;

    _nameController = TextEditingController(text: initial?.name ?? '');
    _setsController = TextEditingController(
      text: initial != null && initial.sets > 0 ? '${initial.sets}' : '',
    );
    _repsController = TextEditingController(
      text: initial != null && initial.reps > 0 ? '${initial.reps}' : '',
    );
    _weightController = TextEditingController(
      text: initial != null
          ? UnitsFormatter.formatWeight(
              initial.weightKg,
              _weightUnit,
              includeUnit: false,
            )
          : '0',
    );
    _addedWeightController = TextEditingController(
      text: initial?.addedWeightKg != null && initial!.addedWeightKg! > 0
          ? UnitsFormatter.formatWeight(
              initial.addedWeightKg!,
              _weightUnit,
              includeUnit: false,
            )
          : '',
    );
    _distanceController = TextEditingController(
      text: initial?.distanceKm != null
          ? UnitsFormatter.formatDistanceDecimal(
              initial!.distanceKm!,
              _distanceUnit,
              includeUnit: false,
            )
          : '',
    );
    _durationController = TextEditingController(
      text: initial?.durationMin != null
          ? (initial!.durationMin! == initial.durationMin!.roundToDouble()
              ? '${initial.durationMin!.round()}'
              : '${initial.durationMin!}')
          : '',
    );
    _holdCountController = TextEditingController(
      text: initial != null &&
              initial.exerciseType == ExerciseType.timed &&
              initial.sets > 0
          ? '${initial.sets}'
          : '',
    );
    _holdSecondsController = TextEditingController(
      text: initial?.holdSeconds != null && initial!.holdSeconds! > 0
          ? '${initial.holdSeconds}'
          : '',
    );
    _librarySearchController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    _addedWeightController.dispose();
    _distanceController.dispose();
    _durationController.dispose();
    _holdCountController.dispose();
    _holdSecondsController.dispose();
    _librarySearchController.dispose();
    super.dispose();
  }

  bool get _hasTypeSpecificInput {
    return switch (_type) {
      ExerciseType.strength =>
        _setsController.text.trim().isNotEmpty ||
            _repsController.text.trim().isNotEmpty ||
            (_weightController.text.trim().isNotEmpty &&
                _weightController.text.trim() != '0'),
      ExerciseType.bodyweight =>
        _setsController.text.trim().isNotEmpty ||
            _repsController.text.trim().isNotEmpty ||
            _addedWeightController.text.trim().isNotEmpty,
      ExerciseType.distance =>
        _distanceController.text.trim().isNotEmpty ||
            _durationController.text.trim().isNotEmpty,
      ExerciseType.timed =>
        _durationController.text.trim().isNotEmpty ||
            _holdCountController.text.trim().isNotEmpty ||
            _holdSecondsController.text.trim().isNotEmpty,
    };
  }

  Future<void> _onSelectType(ExerciseType next) async {
    if (next == _type) return;
    if (_hasTypeSpecificInput) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Change exercise type?'),
          content: Text(
            'Switching to ${next.label} clears fields that do not apply.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Switch'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _type = next;
      _submitted = false;
      _setsController.clear();
      _repsController.clear();
      _weightController.text = '0';
      _addedWeightController.clear();
      _distanceController.clear();
      _durationController.clear();
      _holdCountController.clear();
      _holdSecondsController.clear();
    });
  }

  void _applyLibraryItem(LibraryExercise item) {
    setState(() {
      _showLibrary = false;
      _type = item.type;
      _nameController.text = item.name;
      _setsController.text = item.defaultSets > 0 ? '${item.defaultSets}' : '';
      _repsController.text = item.defaultReps > 0 ? '${item.defaultReps}' : '';
      _weightController.text = item.defaultWeightKg > 0
          ? UnitsFormatter.formatWeight(
              item.defaultWeightKg,
              _weightUnit,
              includeUnit: false,
            )
          : '0';
      _addedWeightController.text = item.defaultAddedWeightKg != null
          ? UnitsFormatter.formatWeight(
              item.defaultAddedWeightKg!,
              _weightUnit,
              includeUnit: false,
            )
          : '';
      _distanceController.text = item.defaultDistanceKm != null
          ? UnitsFormatter.formatDistanceDecimal(
              item.defaultDistanceKm!,
              _distanceUnit,
              includeUnit: false,
            )
          : '';
      _durationController.text = item.defaultDurationMin != null
          ? '${item.defaultDurationMin!.round()}'
          : '';
      _holdCountController.text =
          item.type == ExerciseType.timed && item.defaultSets > 0
              ? '${item.defaultSets}'
              : '';
      _holdSecondsController.text = item.defaultHoldSeconds != null
          ? '${item.defaultHoldSeconds}'
          : '';
    });
  }

  void _save() {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final name = _nameController.text.trim();
    final initial = widget.initial;

    final ExerciseDraft draft;
    switch (_type) {
      case ExerciseType.strength:
        final entered = double.parse(_weightController.text.trim());
        draft = ExerciseDraft(
          id: initial?.id,
          createdAt: initial?.createdAt,
          name: name,
          exerciseType: ExerciseType.strength,
          sets: int.parse(_setsController.text.trim()),
          reps: int.parse(_repsController.text.trim()),
          weightKg: UnitsFormatter.displayToKg(entered, _weightUnit),
        );
      case ExerciseType.bodyweight:
        final addedRaw = _addedWeightController.text.trim();
        final addedKg = addedRaw.isEmpty
            ? null
            : UnitsFormatter.displayToKg(double.parse(addedRaw), _weightUnit);
        draft = ExerciseDraft(
          id: initial?.id,
          createdAt: initial?.createdAt,
          name: name,
          exerciseType: ExerciseType.bodyweight,
          sets: int.parse(_setsController.text.trim()),
          reps: int.parse(_repsController.text.trim()),
          addedWeightKg: addedKg,
        );
      case ExerciseType.distance:
        final enteredDist = double.parse(_distanceController.text.trim());
        final distKm = UnitsFormatter.displayToKm(enteredDist, _distanceUnit);
        final durMin = double.parse(_durationController.text.trim());
        draft = ExerciseDraft(
          id: initial?.id,
          createdAt: initial?.createdAt,
          name: name,
          exerciseType: ExerciseType.distance,
          distanceKm: distKm,
          durationMin: durMin,
        );
      case ExerciseType.timed:
        final durMin = double.parse(_durationController.text.trim());
        final holdCount = int.tryParse(_holdCountController.text.trim()) ?? 0;
        final holdSec = int.tryParse(_holdSecondsController.text.trim());
        draft = ExerciseDraft(
          id: initial?.id,
          createdAt: initial?.createdAt,
          name: name,
          exerciseType: ExerciseType.timed,
          sets: holdCount,
          durationMin: durMin,
          holdSeconds: holdSec,
        );
    }

    Navigator.of(context).pop(draft);
  }

  String? _validateWeight(String? value) {
    if (_weightUnit == WeightUnit.kg) {
      return FormValidators.exerciseWeightKg(value);
    }
    if (value == null || value.trim().isEmpty) {
      return 'Weight is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 1100) {
      return 'Weight must be between 0 and 1100 lb';
    }
    return null;
  }

  String? _validateOptionalAddedWeight(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim());
    final max = _weightUnit == WeightUnit.kg ? 200.0 : 440.0;
    if (parsed == null || parsed < 0 || parsed > max) {
      return 'Added weight must be between 0 and ${max.round()} ${_weightUnit.label}';
    }
    return null;
  }

  String? _validateDistance(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Distance is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return 'Enter a valid distance';
    final km = UnitsFormatter.displayToKm(parsed, _distanceUnit);
    if (km < ExerciseMetrics.minDistanceKm || km > ExerciseMetrics.maxDistanceKm) {
      return 'Distance must be between 0.1 and 500 km';
    }
    return null;
  }

  String? _validateBodyweightReps(String? value) {
    if (value == null || value.trim().isEmpty) return 'Reps is required';
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 200) {
      return 'Reps must be between 1 and 200';
    }
    return null;
  }

  String _livePacePreview() {
    final distRaw = double.tryParse(_distanceController.text.trim());
    final durRaw = double.tryParse(_durationController.text.trim());
    if (distRaw == null || durRaw == null || distRaw <= 0 || durRaw <= 0) {
      return 'Pace: —';
    }
    final distKm = UnitsFormatter.displayToKm(distRaw, _distanceUnit);
    final formatted = UnitsFormatter.formatPace(distKm, durRaw, _distanceUnit);
    return formatted.isEmpty ? 'Pace: —' : 'Pace: $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.initial != null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppConstants.pagePadding,
          16,
          AppConstants.pagePadding,
          16 + bottomInset,
        ),
        child: SingleChildScrollView(
          child: _showLibrary
              ? _buildLibraryView(theme, colors)
              : _buildFormView(theme, colors, isEditing),
        ),
      ),
    );
  }

  Widget _buildLibraryView(ThemeData theme, ColorScheme colors) {
    final prefs = ref.read(sharedPreferencesProvider);
    final recentNames = RecentExercisesStore(prefs).getRecentNames();
    final query = _librarySearchController.text.trim().toLowerCase();

    final recentItems = recentNames
        .map(ExerciseLibrary.findByName)
        .whereType<LibraryExercise>()
        .where((e) => query.isEmpty || e.name.toLowerCase().contains(query))
        .toList();

    final filtered = ExerciseLibrary.all
        .where((e) => query.isEmpty || e.name.toLowerCase().contains(query))
        .toList();

    final grouped = <String, List<LibraryExercise>>{};
    for (final item in filtered) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Exercise library',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _showLibrary = false),
              child: const Text('Custom exercise'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _librarySearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search exercises',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        if (recentItems.isNotEmpty) ...[
          Text(
            'Recent',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          ...recentItems.map((item) => _LibraryTile(
                item: item,
                onTap: () => _applyLibraryItem(item),
              )),
          const Divider(),
        ],
        ...grouped.entries.map((entry) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(
                  entry.key,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...entry.value.map((item) => _LibraryTile(
                    item: item,
                    onTap: () => _applyLibraryItem(item),
                  )),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildFormView(ThemeData theme, ColorScheme colors, bool isEditing) {
    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEditing ? 'Edit exercise' : 'Add exercise',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showLibrary = true),
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('Library'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final tileWidth = (constraints.maxWidth - spacing) / 2;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: ExerciseType.values.map((t) {
                  final selected = _type == t;
                  return SizedBox(
                    width: tileWidth,
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: '${t.label}: ${t.hint}',
                      child: InkWell(
                        onTap: () => _onSelectType(t),
                        borderRadius:
                            BorderRadius.circular(AppConstants.buttonRadius),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: AppConstants.minTouchTarget,
                          ),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.primaryContainer
                                : colors.surface,
                            borderRadius: BorderRadius.circular(
                              AppConstants.buttonRadius,
                            ),
                            border: Border.all(
                              color: selected ? colors.primary : colors.outline,
                              width: selected ? 2 : 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                iconForExerciseType(t),
                                size: 20,
                                color: selected
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      t.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? colors.primary
                                            : colors.onSurface,
                                      ),
                                    ),
                                    Text(
                                      t.hint,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 14),
          VitaTextField(
            label: 'Exercise name',
            controller: _nameController,
            hintText: _type == ExerciseType.distance
                ? 'e.g. Running'
                : (_type == ExerciseType.timed
                    ? 'e.g. Yoga Flow'
                    : 'e.g. Bench Press'),
            textInputAction: TextInputAction.next,
            validator: FormValidators.exerciseName,
          ),
          const SizedBox(height: 12),
          ..._buildTypeFields(theme, colors),
          const SizedBox(height: 20),
          VitaButton(
            label: 'Save',
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildTypeFields(ThemeData theme, ColorScheme colors) {
    switch (_type) {
      case ExerciseType.strength:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: VitaTextField(
                  label: 'Sets',
                  controller: _setsController,
                  hintText: '1-20',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.exerciseSets,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: VitaTextField(
                  label: 'Reps',
                  controller: _repsController,
                  hintText: '1-100',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.exerciseReps,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          VitaTextField(
            label: 'Weight (${_weightUnit.label})',
            controller: _weightController,
            hintText: _weightUnit == WeightUnit.kg ? '0-500' : '0-1100',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            validator: _validateWeight,
          ),
        ];

      case ExerciseType.bodyweight:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: VitaTextField(
                  label: 'Sets',
                  controller: _setsController,
                  hintText: '1-20',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.exerciseSets,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: VitaTextField(
                  label: 'Reps',
                  controller: _repsController,
                  hintText: '1-200',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: _validateBodyweightReps,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          VitaTextField(
            label: 'Added weight (optional, ${_weightUnit.label})',
            controller: _addedWeightController,
            hintText: '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            validator: _validateOptionalAddedWeight,
          ),
          const SizedBox(height: 4),
          Text(
            'Leave empty to use your body weight only',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ];

      case ExerciseType.distance:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: VitaTextField(
                  label: 'Distance (${_distanceUnit.label})',
                  controller: _distanceController,
                  hintText: 'e.g. 5.0',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  validator: _validateDistance,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: VitaTextField(
                  label: 'Duration (min)',
                  controller: _durationController,
                  hintText: '1-1440',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  validator: FormValidators.distanceDurationMin,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
            ),
            child: Text(
              _livePacePreview(),
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ];

      case ExerciseType.timed:
        return [
          VitaTextField(
            label: 'Duration (min)',
            controller: _durationController,
            hintText: '1-600',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            validator: FormValidators.timedDurationMin,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: VitaTextField(
                  label: 'Number of holds',
                  controller: _holdCountController,
                  hintText: 'Optional',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.optionalHoldCount,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: VitaTextField(
                  label: 'Seconds per hold',
                  controller: _holdSecondsController,
                  hintText: 'Optional',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  validator: FormValidators.optionalHoldSeconds,
                ),
              ),
            ],
          ),
        ];
    }
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({required this.item, required this.onTap});

  final LibraryExercise item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        iconForExerciseType(item.type),
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(item.name),
      subtitle: Text(item.type.label),
      onTap: onTap,
    );
  }
}
