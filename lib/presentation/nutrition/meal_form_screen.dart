import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/quick_add_foods.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../core/widgets/vita_sync_chip.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../data/local/tables.dart';
import 'meal_form_view_model.dart';

/// Reusable screen for adding (`/meals/new`) or editing (`/meals/:id/edit`) a meal.
class MealFormScreen extends ConsumerStatefulWidget {
  const MealFormScreen({
    super.key,
    this.mealId,
    this.initialDate,
  });

  final String? mealId;
  final DateTime? initialDate;

  @override
  ConsumerState<MealFormScreen> createState() => _MealFormScreenState();
}

class _MealFormScreenState extends ConsumerState<MealFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _carbsController = TextEditingController();
  final _fatController = TextEditingController();
  final _notesController = TextEditingController();

  bool _submitted = false;
  bool _syncedControllers = false;

  MealFormArgs get _args =>
      MealFormArgs(mealId: widget.mealId, initialDate: widget.initialDate);

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncControllersFromState(MealFormState formState) {
    if (_syncedControllers || formState.isLoading) return;
    _syncedControllers = true;
    _nameController.text = formState.name;
    _caloriesController.text = formState.caloriesText;
    _proteinController.text = formState.proteinText;
    _carbsController.text = formState.carbsText;
    _fatController.text = formState.fatText;
    _notesController.text = formState.notes;
  }

  void _applyQuickAdd(QuickAddFood food) {
    final notifier = ref.read(mealFormProvider(_args).notifier);
    notifier.applyQuickAdd(food);
    final updated = ref.read(mealFormProvider(_args));
    _nameController.text = updated.name;
    _caloriesController.text = updated.caloriesText;
    _proteinController.text = updated.proteinText;
    _carbsController.text = updated.carbsText;
    _fatController.text = updated.fatText;
  }

  Future<void> _pickDateTime(MealFormState formState) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: formState.loggedAt.isAfter(now) ? now : formState.loggedAt,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(formState.loggedAt),
    );
    if (!mounted) return;

    var combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime?.hour ?? formState.loggedAt.hour,
      pickedTime?.minute ?? formState.loggedAt.minute,
    );
    if (combined.isAfter(now)) {
      combined = now;
    }

    ref.read(mealFormProvider(_args).notifier).setLoggedAt(combined);
  }

  Future<void> _save() async {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final notifier = ref.read(mealFormProvider(_args).notifier);
    notifier.setName(_nameController.text);
    notifier.setCaloriesText(_caloriesController.text);
    notifier.setProteinText(_proteinController.text);
    notifier.setCarbsText(_carbsController.text);
    notifier.setFatText(_fatController.text);
    notifier.setNotes(_notesController.text);

    final result = await notifier.save();
    if (!mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.mealId != null ? 'Meal updated' : 'Meal saved',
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
        title: const Text('Delete meal?'),
        content: const Text('This meal will be removed from your log.'),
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

    final result = await ref.read(mealFormProvider(_args).notifier).delete();
    if (!mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meal deleted')),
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
    final state = ref.watch(mealFormProvider(_args));
    _syncControllersFromState(state);

    final isBusy = state.isSaving || state.isDeleting;
    final dateLabel =
        DateFormat('EEE, d MMM yyyy • h:mm a').format(state.loggedAt);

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
          title: Text(state.isEditMode ? 'Edit meal' : 'Add meal'),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(child: VitaSyncChip()),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.pagePadding,
              8,
              AppConstants.pagePadding,
              12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VitaButton(
                  label: 'Save meal',
                  isLoading: state.isSaving,
                  onPressed: isBusy ? null : _save,
                ),
                if (state.isEditMode) ...[
                  const SizedBox(height: 8),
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
                    label: const Text('Delete meal'),
                  ),
                ],
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: state.isLoading
              ? const VitaLoader(message: 'Loading meal...')
              : state.loadError != null
                  ? VitaErrorView(
                      message: state.loadError!,
                      onRetry: () => ref.invalidate(mealFormProvider(_args)),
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
                            Text(
                              'Quick add',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 48,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: QuickAddFoods.items.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final food = QuickAddFoods.items[index];
                                  return VitaChip(
                                    label: '${food.name} ${food.calories}',
                                    selected: state.name == food.name,
                                    onSelected: (_) => _applyQuickAdd(food),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            VitaTextField(
                              label: 'Meal name',
                              controller: _nameController,
                              hintText: 'e.g. Grilled chicken salad',
                              enabled: !isBusy,
                              onChanged: (v) => ref
                                  .read(mealFormProvider(_args).notifier)
                                  .setName(v),
                              validator: FormValidators.mealName,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Meal type',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: MealType.values.map((type) {
                                final label = switch (type) {
                                  MealType.breakfast => 'Breakfast',
                                  MealType.lunch => 'Lunch',
                                  MealType.dinner => 'Dinner',
                                  MealType.snack => 'Snack',
                                };
                                return VitaChip(
                                  label: label,
                                  selected: state.mealType == type,
                                  onSelected: (_) => ref
                                      .read(mealFormProvider(_args).notifier)
                                      .setMealType(type),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            VitaTextField(
                              label: 'Calories (kcal)',
                              controller: _caloriesController,
                              hintText: '1-5000',
                              keyboardType: TextInputType.number,
                              enabled: !isBusy,
                              onChanged: (v) => ref
                                  .read(mealFormProvider(_args).notifier)
                                  .setCaloriesText(v),
                              validator: FormValidators.mealCalories,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: VitaTextField(
                                    label: 'Protein (g)',
                                    controller: _proteinController,
                                    hintText: '0',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    enabled: !isBusy,
                                    onChanged: (v) => ref
                                        .read(mealFormProvider(_args).notifier)
                                        .setProteinText(v),
                                    validator: (v) => FormValidators.mealMacroG(
                                      v,
                                      label: 'Protein',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: VitaTextField(
                                    label: 'Carbs (g)',
                                    controller: _carbsController,
                                    hintText: '0',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    enabled: !isBusy,
                                    onChanged: (v) => ref
                                        .read(mealFormProvider(_args).notifier)
                                        .setCarbsText(v),
                                    validator: (v) => FormValidators.mealMacroG(
                                      v,
                                      label: 'Carbs',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: VitaTextField(
                                    label: 'Fat (g)',
                                    controller: _fatController,
                                    hintText: '0',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    enabled: !isBusy,
                                    onChanged: (v) => ref
                                        .read(mealFormProvider(_args).notifier)
                                        .setFatText(v),
                                    validator: (v) => FormValidators.mealMacroG(
                                      v,
                                      label: 'Fat',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Date & time',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            VitaCard(
                              onTap:
                                  isBusy ? null : () => _pickDateTime(state),
                              semanticLabel: 'Logged at: $dateLabel',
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
                              hintText: 'Any extra details...',
                              maxLines: 3,
                              enabled: !isBusy,
                              onChanged: (v) => ref
                                  .read(mealFormProvider(_args).notifier)
                                  .setNotes(v),
                              validator: FormValidators.mealNotes,
                            ),
                          ],
                        ),
                      ),
                    ),
        ),
      ),
    );
  }
}
