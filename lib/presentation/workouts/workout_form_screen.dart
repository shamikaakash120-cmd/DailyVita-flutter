import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/workout_templates.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../data/local/tables.dart';
import '../../domain/exercise_type.dart';
import '../../providers/app_providers.dart';
import '../profile/profile_view_model.dart';
import 'widgets/exercise_editor_sheet.dart';
import 'workout_form_view_model.dart';

/// Reusable screen for creating (`/workouts/new`) or editing (`/workouts/:id/edit`)
/// a workout and its exercises.
class WorkoutFormScreen extends ConsumerStatefulWidget {
  const WorkoutFormScreen({super.key, this.workoutId});

  final String? workoutId;

  @override
  ConsumerState<WorkoutFormScreen> createState() => _WorkoutFormScreenState();
}

class _WorkoutFormScreenState extends ConsumerState<WorkoutFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _durationController = TextEditingController();
  final _notesController = TextEditingController();
  bool _submitted = false;
  bool _syncedControllers = false;

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncControllersFromState(WorkoutFormState formState) {
    if (_syncedControllers || formState.isLoading) return;
    _syncedControllers = true;
    _nameController.text = formState.name;
    _durationController.text = formState.durationText;
    _notesController.text = formState.notes;
  }

  Future<void> _pickDateTime(WorkoutFormState formState) async {
    final now = DateTime.now();
    final maxDate = DateTime(now.year + 1, 12, 31);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: formState.performedAt.isAfter(maxDate)
          ? now
          : formState.performedAt,
      firstDate: DateTime(2020),
      lastDate: maxDate,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(formState.performedAt),
    );
    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    ref
        .read(workoutFormProvider(widget.workoutId).notifier)
        .setPerformedAt(combined);
  }

  Future<void> _openExerciseSheet({
    int? editIndex,
    ExerciseDraft? initial,
  }) async {
    final draft = await showModalBottomSheet<ExerciseDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ExerciseEditorSheet(initial: initial),
    );
    if (draft == null || !mounted) return;

    final notifier = ref.read(workoutFormProvider(widget.workoutId).notifier);
    if (editIndex != null) {
      notifier.updateExercise(editIndex, draft);
    } else {
      notifier.addExercise(draft);
      final updated = ref.read(workoutFormProvider(widget.workoutId));
      if (_durationController.text.trim().isEmpty &&
          updated.durationText.isNotEmpty) {
        _durationController.text = updated.durationText;
      }
    }
  }

  Future<void> _openTemplateSheet(WorkoutFormState state) async {
    final selected = await showModalBottomSheet<WorkoutTemplate>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Start from a template',
                style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: WorkoutTemplates.all.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final tpl = WorkoutTemplates.all[index];
                    return VitaCard(
                      onTap: () => Navigator.of(sheetContext).pop(tpl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  tpl.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${tpl.estimatedDurationMin} min',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tpl.description,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;

    final hasExisting = _nameController.text.trim().isNotEmpty ||
        state.exercises.isNotEmpty;
    if (hasExisting) {
      final overwrite = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Replace current workout?'),
          content: Text(
            'Loading "${selected.title}" replaces your current name and exercises.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Use template'),
            ),
          ],
        ),
      );
      if (overwrite != true || !mounted) return;
    }

    ref.read(workoutFormProvider(widget.workoutId).notifier).applyTemplate(selected);
    _nameController.text = selected.title;
    _durationController.text = '${selected.estimatedDurationMin}';
  }

  Future<void> _save() async {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final notifier = ref.read(workoutFormProvider(widget.workoutId).notifier);
    notifier.setName(_nameController.text);
    notifier.setDurationText(_durationController.text);
    notifier.setNotes(_notesController.text);

    final result = await notifier.save();
    if (!mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.workoutId != null ? 'Workout updated' : 'Workout saved',
            ),
          ),
        );
        context.pop();
      },
      failure: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text('This workout will be removed from your log.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          VitaButton(
            label: 'Delete',
            variant: VitaButtonVariant.destructive,
            fullWidth: false,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ref
        .read(workoutFormProvider(widget.workoutId).notifier)
        .delete();
    if (!mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Workout deleted')));
        context.pop();
      },
      failure: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  Future<bool> _confirmDiscard() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved changes. Are you sure you want to leave?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          VitaButton(
            label: 'Discard',
            variant: VitaButtonVariant.destructive,
            fullWidth: false,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(workoutFormProvider(widget.workoutId));
    _syncControllersFromState(state);

    final isBusy = state.isSaving || state.isDeleting;
    final dateLabel = DateFormat('EEE, d MMM yyyy • h:mm a')
        .format(state.performedAt);

    return PopScope(
      canPop: !state.isDirty || isBusy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(state.isEditMode ? 'Edit workout' : 'New workout'),
          actions: [
            if (state.isEditMode && state.existingWorkout != null)
              IconButton(
                tooltip: 'Save as routine',
                onPressed: isBusy
                    ? null
                    : () async {
                        final workout = state.existingWorkout!;
                        final routineRepo =
                            ref.read(routineRepositoryProvider);
                        final exercises = await ref
                            .read(workoutRepositoryProvider)
                            .getExercisesForWorkout(workout.userId, workout.id);
                        final res = await routineRepo.saveAsRoutine(
                          source: workout,
                          exercises: exercises,
                        );
                        if (!context.mounted) return;
                        res.when(
                          success: (_) =>
                              ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Saved as routine')),
                          ),
                          failure: (err) =>
                              ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err.message),
                              backgroundColor: colors.error,
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.bookmark_add_outlined),
              ),
          ],
        ),
        body: SafeArea(
          child: state.isLoading
              ? const VitaLoader(message: 'Loading workout...')
              : state.loadError != null
              ? VitaErrorView(
                  title: 'Not found',
                  message: state.loadError!,
                  onRetry: () =>
                      ref.invalidate(workoutFormProvider(widget.workoutId)),
                  onGoBack: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppConstants.pagePadding),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _submitted
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!state.isEditMode) ...[
                          VitaButton(
                            label: 'Start from a template',
                            icon: Icons.auto_awesome_outlined,
                            variant: VitaButtonVariant.outlined,
                            onPressed:
                                isBusy ? null : () => _openTemplateSheet(state),
                          ),
                          const SizedBox(height: 16),
                        ],
                        VitaTextField(
                          label: 'Workout name',
                          controller: _nameController,
                          hintText: 'e.g. Upper Body Push',
                          enabled: !isBusy,
                          onChanged: (v) => ref
                              .read(
                                workoutFormProvider(widget.workoutId).notifier,
                              )
                              .setName(v),
                          validator: FormValidators.workoutName,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Type',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            VitaChip(
                              label: 'Strength',
                              selected: state.type == WorkoutType.strength,
                              onSelected: (_) => ref
                                  .read(
                                    workoutFormProvider(widget.workoutId)
                                        .notifier,
                                  )
                                  .setType(WorkoutType.strength),
                            ),
                            VitaChip(
                              label: 'Cardio',
                              selected: state.type == WorkoutType.cardio,
                              onSelected: (_) => ref
                                  .read(
                                    workoutFormProvider(widget.workoutId)
                                        .notifier,
                                  )
                                  .setType(WorkoutType.cardio),
                            ),
                            VitaChip(
                              label: 'Bodyweight',
                              selected: state.type == WorkoutType.bodyweight ||
                                  state.type == WorkoutType.home,
                              onSelected: (_) => ref
                                  .read(
                                    workoutFormProvider(widget.workoutId)
                                        .notifier,
                                  )
                                  .setType(WorkoutType.bodyweight),
                            ),
                            VitaChip(
                              label: 'Yoga and Mobility',
                              selected:
                                  state.type == WorkoutType.yogaAndMobility,
                              onSelected: (_) => ref
                                  .read(
                                    workoutFormProvider(widget.workoutId)
                                        .notifier,
                                  )
                                  .setType(WorkoutType.yogaAndMobility),
                            ),
                            VitaChip(
                              label: 'Recovery',
                              selected: state.type == WorkoutType.recovery,
                              onSelected: (_) => ref
                                  .read(
                                    workoutFormProvider(widget.workoutId)
                                        .notifier,
                                  )
                                  .setType(WorkoutType.recovery),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        VitaTextField(
                          label: 'Duration (minutes)',
                          controller: _durationController,
                          hintText: '1-600',
                          keyboardType: TextInputType.number,
                          enabled: !isBusy,
                          onChanged: (v) => ref
                              .read(
                                workoutFormProvider(widget.workoutId).notifier,
                              )
                              .setDurationText(v),
                          validator: FormValidators.workoutDuration,
                        ),
                        if (ref.watch(profileGoalsProvider).value?.bodyWeightKg !=
                                null &&
                            (int.tryParse(_durationController.text.trim()) ??
                                    0) >
                                0) ...[
                          const SizedBox(height: 6),
                          Builder(
                            builder: (context) {
                              final bw = ref
                                  .watch(profileGoalsProvider)
                                  .value!
                                  .bodyWeightKg!;
                              final dur = int.parse(
                                _durationController.text.trim(),
                              );
                              final met = CalorieEstimateService.metFor(
                                name: _nameController.text,
                                workoutTypeName: state.type.name,
                              );
                              final kcal =
                                  CalorieEstimateService.estimateCalories(
                                bodyWeightKg: bw,
                                durationMin: dur,
                                met: met,
                              );
                              if (kcal == null) return const SizedBox.shrink();
                              return Text(
                                'About $kcal kcal burned · Estimate',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              );
                            },
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Date & time performed',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        VitaCard(
                          onTap: isBusy ? null : () => _pickDateTime(state),
                          semanticLabel: 'Date performed: $dateLabel',
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 20,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  dateLabel,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: colors.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        VitaTextField(
                          label: 'Notes (optional)',
                          controller: _notesController,
                          hintText: 'How did the session feel?',
                          maxLines: 3,
                          enabled: !isBusy,
                          onChanged: (v) => ref
                              .read(
                                workoutFormProvider(widget.workoutId).notifier,
                              )
                              .setNotes(v),
                          validator: FormValidators.workoutNotes,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Exercises',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${state.exercises.length}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (state.exercises.isNotEmpty) ...[
                          ReorderableListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: state.exercises.length,
                            onReorderItem: (oldIndex, newIndex) => ref
                                .read(
                                  workoutFormProvider(widget.workoutId)
                                      .notifier,
                                )
                                .reorderExercises(oldIndex, newIndex),
                            itemBuilder: (context, index) {
                              final ex = state.exercises[index];
                              return Padding(
                                key: ValueKey('${ex.id ?? ex.name}_$index'),
                                padding: const EdgeInsets.only(bottom: 8),
                                child: VitaCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          child: Icon(
                                            Icons.drag_handle,
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(right: 8),
                                        child: Icon(
                                          iconForExerciseType(ex.exerciseType),
                                          size: 18,
                                          color: colors.primary,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ex.name,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              ex.formattedSummary(
                                                ref
                                                    .watch(unitsProvider)
                                                    .weightUnit,
                                                ref
                                                    .watch(unitsProvider)
                                                    .distanceUnit,
                                              ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit exercise',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: isBusy
                                            ? null
                                            : () => _openExerciseSheet(
                                                editIndex: index,
                                                initial: ex,
                                              ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove exercise',
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: colors.error,
                                        ),
                                        onPressed: isBusy
                                            ? null
                                            : () => ref
                                                  .read(
                                                    workoutFormProvider(
                                                      widget.workoutId,
                                                    ).notifier,
                                                  )
                                                  .removeExercise(index),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                        VitaButton(
                          label: '+ Add exercise',
                          variant: VitaButtonVariant.outlined,
                          onPressed: isBusy ? null : () => _openExerciseSheet(),
                        ),
                        const SizedBox(height: 24),
                        VitaButton(
                          label: state.isEditMode
                              ? 'Save changes'
                              : 'Save workout',
                          isLoading: state.isSaving,
                          onPressed: isBusy ? null : _save,
                        ),
                        if (state.isEditMode) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: isBusy ? null : _confirmAndDelete,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.error,
                              side: BorderSide(color: colors.error, width: 1.5),
                              minimumSize: const Size(
                                double.infinity,
                                AppConstants.minTouchTarget,
                              ),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete workout'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
