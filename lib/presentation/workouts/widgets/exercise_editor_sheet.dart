import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/validators/form_validators.dart';
import '../../../core/widgets/vita_button.dart';
import '../../../core/widgets/vita_text_field.dart';
import '../workout_form_view_model.dart';

/// Modal bottom sheet for adding or editing a single [ExerciseDraft].
class ExerciseEditorSheet extends StatefulWidget {
  const ExerciseEditorSheet({super.key, this.initial});

  final ExerciseDraft? initial;

  @override
  State<ExerciseEditorSheet> createState() => _ExerciseEditorSheetState();
}

class _ExerciseEditorSheetState extends State<ExerciseEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _setsController;
  late final TextEditingController _repsController;
  late final TextEditingController _weightController;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _setsController = TextEditingController(
      text: initial != null ? '${initial.sets}' : '',
    );
    _repsController = TextEditingController(
      text: initial != null ? '${initial.reps}' : '',
    );
    _weightController = TextEditingController(
      text: initial != null
          ? (initial.weightKg == initial.weightKg.roundToDouble()
              ? '${initial.weightKg.toInt()}'
              : '${initial.weightKg}')
          : '0',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    Navigator.of(context).pop(
      ExerciseDraft(
        id: widget.initial?.id,
        createdAt: widget.initial?.createdAt,
        name: _nameController.text.trim(),
        sets: int.parse(_setsController.text.trim()),
        reps: int.parse(_repsController.text.trim()),
        weightKg: double.parse(_weightController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          child: Form(
            key: _formKey,
            autovalidateMode: _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isEditing ? 'Edit exercise' : 'Add exercise',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                VitaTextField(
                  label: 'Exercise name',
                  controller: _nameController,
                  hintText: 'e.g. Bench Press',
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.exerciseName,
                ),
                const SizedBox(height: 12),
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
                  label: 'Weight (kg)',
                  controller: _weightController,
                  hintText: '0-500',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  validator: FormValidators.exerciseWeightKg,
                ),
                const SizedBox(height: 20),
                VitaButton(
                  label: 'Save',
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
