import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/food_library.dart';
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
import '../../domain/meal_nutrition_scaler.dart';
import 'meal_form_view_model.dart';
import 'widgets/food_picker_sheet.dart';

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
  final _amountController = TextEditingController();
  final _per100CaloriesController = TextEditingController();
  final _per100ProteinController = TextEditingController();
  final _per100CarbsController = TextEditingController();
  final _per100FatController = TextEditingController();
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
    _amountController.dispose();
    _per100CaloriesController.dispose();
    _per100ProteinController.dispose();
    _per100CarbsController.dispose();
    _per100FatController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncTextIfChanged(TextEditingController controller, String value) {
    if (controller.text != value) {
      controller.text = value;
    }
  }

  void _syncAllFromState(MealFormState formState) {
    _syncTextIfChanged(_nameController, formState.name);
    _syncTextIfChanged(_amountController, formState.quantityAmountText);
    _syncTextIfChanged(_per100CaloriesController, formState.per100CaloriesText);
    _syncTextIfChanged(_per100ProteinController, formState.per100ProteinText);
    _syncTextIfChanged(_per100CarbsController, formState.per100CarbsText);
    _syncTextIfChanged(_per100FatController, formState.per100FatText);
    _syncTextIfChanged(_caloriesController, formState.caloriesText);
    _syncTextIfChanged(_proteinController, formState.proteinText);
    _syncTextIfChanged(_carbsController, formState.carbsText);
    _syncTextIfChanged(_fatController, formState.fatText);
    _syncTextIfChanged(_notesController, formState.notes);
  }

  void _syncControllersFromState(MealFormState formState) {
    if (_syncedControllers || formState.isLoading) return;
    _syncedControllers = true;
    _syncAllFromState(formState);
  }

  void _applyQuickAdd(QuickAddFood food) {
    final notifier = ref.read(mealFormProvider(_args).notifier);
    notifier.applyQuickAdd(food);
    _syncAllFromState(ref.read(mealFormProvider(_args)));
  }

  Future<void> _openFoodPicker() async {
    final picked = await showModalBottomSheet<FoodItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FoodPickerSheet(),
    );
    if (picked == null || !mounted) return;
    final notifier = ref.read(mealFormProvider(_args).notifier);
    notifier.applyFoodItem(picked);
    _syncAllFromState(ref.read(mealFormProvider(_args)));
  }

  Future<void> _pickDateTime(MealFormState formState) async {
    final now = DateTime.now();
    final maxDate = DateTime(now.year + 1, 12, 31);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: formState.loggedAt.isAfter(maxDate)
          ? now
          : formState.loggedAt,
      firstDate: DateTime(2020),
      lastDate: maxDate,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(formState.loggedAt),
    );
    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    ref.read(mealFormProvider(_args).notifier).setLoggedAt(combined);
  }

  Future<void> _save() async {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final notifier = ref.read(mealFormProvider(_args).notifier);
    final current = ref.read(mealFormProvider(_args));
    notifier.setName(_nameController.text);
    notifier.setNotes(_notesController.text);
    if (current.entryMode == MealNutritionEntryMode.total) {
      notifier.setCaloriesText(_caloriesController.text);
      notifier.setProteinText(_proteinController.text);
      notifier.setCarbsText(_carbsController.text);
      notifier.setFatText(_fatController.text);
    }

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
    final portionShortcuts = state.quantityUnit == MealQuantityUnit.serving
        ? const [0.5, 1.0, 1.5, 2.0]
        : const [50.0, 100.0, 150.0, 200.0];
    final stepDelta = state.quantityUnit == MealQuantityUnit.serving ? 0.5 : 10.0;
    final per100Label = switch (state.quantityUnit) {
      MealQuantityUnit.g => 'Per 100 g',
      MealQuantityUnit.ml => 'Per 100 ml',
      MealQuantityUnit.serving =>
        state.servingSizeG != null ? 'Per 100 g' : 'Per serving',
    };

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
          actions: [
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: VitaSyncChip(),
            ),
            if (state.isEditMode)
              IconButton(
                onPressed: isBusy ? null : _confirmAndDelete,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete meal',
                color: colors.error,
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.pagePadding,
              8,
              AppConstants.pagePadding,
              16,
            ),
            child: VitaButton(
              label: state.isEditMode ? 'Save changes' : 'Save meal',
              icon: Icons.check_outlined,
              isLoading: state.isSaving,
              onPressed: isBusy || state.isLoading ? null : _save,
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
                      padding: const EdgeInsets.fromLTRB(
                        AppConstants.pagePadding,
                        12,
                        AppConstants.pagePadding,
                        24,
                      ),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _submitted
                            ? AutovalidateMode.onUserInteraction
                            : AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Quick add',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: isBusy ? null : _openFoodPicker,
                                  icon: const Icon(Icons.search_outlined, size: 18),
                                  label: const Text('Browse foods'),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(
                                      AppConstants.minTouchTarget,
                                      AppConstants.minTouchTarget,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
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
                                    label: food.name,
                                    selected: false,
                                    onSelected: (_) {
                                      if (!isBusy) _applyQuickAdd(food);
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            VitaTextField(
                              label: 'Meal name',
                              controller: _nameController,
                              hintText: 'e.g. Chicken breast',
                              helperText: 'Name only. Enter the amount below.',
                              textCapitalization: TextCapitalization.sentences,
                              textInputAction: TextInputAction.next,
                              enabled: !isBusy,
                              onChanged: (v) => ref
                                  .read(mealFormProvider(_args).notifier)
                                  .setName(v),
                              validator: FormValidators.mealName,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Amount',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: VitaTextField(
                                    label: 'Quantity',
                                    controller: _amountController,
                                    hintText: 'e.g. 150',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    enabled: !isBusy,
                                    onChanged: (v) {
                                      final notifier = ref.read(
                                        mealFormProvider(_args).notifier,
                                      );
                                      notifier.setQuantityAmountText(v);
                                      _syncAllFromState(
                                        ref.read(mealFormProvider(_args)),
                                      );
                                    },
                                    validator: (v) => FormValidators.mealAmount(
                                      v,
                                      required: state.entryMode ==
                                          MealNutritionEntryMode.per100,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 6,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 24),
                                    child: SegmentedButton<MealQuantityUnit>(
                                      showSelectedIcon: false,
                                      segments: const [
                                        ButtonSegment(
                                          value: MealQuantityUnit.g,
                                          label: Text('g'),
                                        ),
                                        ButtonSegment(
                                          value: MealQuantityUnit.ml,
                                          label: Text('ml'),
                                        ),
                                        ButtonSegment(
                                          value: MealQuantityUnit.serving,
                                          label: Text('serving'),
                                        ),
                                      ],
                                      selected: {state.quantityUnit},
                                      onSelectionChanged: isBusy
                                          ? null
                                          : (selection) {
                                              final notifier = ref.read(
                                                mealFormProvider(_args).notifier,
                                              );
                                              notifier.setQuantityUnit(
                                                selection.first,
                                              );
                                              _syncAllFromState(
                                                ref.read(mealFormProvider(_args)),
                                              );
                                            },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: portionShortcuts
                                          .map(
                                            (val) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: VitaChip(
                                                label: MealNutritionScaler
                                                    .formatQuantityNumber(val),
                                                selected:
                                                    state.parsedAmount == val,
                                                onSelected: (_) {
                                                  if (isBusy) return;
                                                  final notifier = ref.read(
                                                    mealFormProvider(_args)
                                                        .notifier,
                                                  );
                                                  notifier.setPortionShortcut(
                                                    val,
                                                  );
                                                  _syncAllFromState(
                                                    ref.read(
                                                      mealFormProvider(_args),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton.outlined(
                                  tooltip: 'Decrease amount',
                                  constraints: const BoxConstraints(
                                    minWidth: AppConstants.minTouchTarget,
                                    minHeight: AppConstants.minTouchTarget,
                                  ),
                                  onPressed: isBusy
                                      ? null
                                      : () {
                                          final notifier = ref.read(
                                            mealFormProvider(_args).notifier,
                                          );
                                          notifier.stepAmount(-stepDelta);
                                          _syncAllFromState(
                                            ref.read(mealFormProvider(_args)),
                                          );
                                        },
                                  icon: const Icon(Icons.remove_outlined),
                                ),
                                const SizedBox(width: 4),
                                IconButton.outlined(
                                  tooltip: 'Increase amount',
                                  constraints: const BoxConstraints(
                                    minWidth: AppConstants.minTouchTarget,
                                    minHeight: AppConstants.minTouchTarget,
                                  ),
                                  onPressed: isBusy
                                      ? null
                                      : () {
                                          final notifier = ref.read(
                                            mealFormProvider(_args).notifier,
                                          );
                                          notifier.stepAmount(stepDelta);
                                          _syncAllFromState(
                                            ref.read(mealFormProvider(_args)),
                                          );
                                        },
                                  icon: const Icon(Icons.add_outlined),
                                ),
                              ],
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
                                  onSelected: (_) {
                                    if (!isBusy) {
                                      ref
                                          .read(mealFormProvider(_args).notifier)
                                          .setMealType(type);
                                    }
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'How do you want to enter nutrition?',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<MealNutritionEntryMode>(
                              segments: [
                                ButtonSegment(
                                  value: MealNutritionEntryMode.per100,
                                  label: Text(per100Label),
                                ),
                                const ButtonSegment(
                                  value: MealNutritionEntryMode.total,
                                  label: Text('Total'),
                                ),
                              ],
                              selected: {state.entryMode},
                              onSelectionChanged: isBusy
                                  ? null
                                  : (selection) {
                                      final notifier = ref.read(
                                        mealFormProvider(_args).notifier,
                                      );
                                      notifier.setEntryMode(selection.first);
                                      _syncAllFromState(
                                        ref.read(mealFormProvider(_args)),
                                      );
                                    },
                            ),
                            const SizedBox(height: 16),
                            if (state.entryMode ==
                                MealNutritionEntryMode.per100) ...[
                              VitaTextField(
                                label: 'Calories ($per100Label)',
                                controller: _per100CaloriesController,
                                hintText: 'e.g. 165',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                textInputAction: TextInputAction.next,
                                enabled: !isBusy,
                                onChanged: (v) {
                                  final notifier = ref.read(
                                    mealFormProvider(_args).notifier,
                                  );
                                  notifier.setPer100CaloriesText(v);
                                  _syncAllFromState(
                                    ref.read(mealFormProvider(_args)),
                                  );
                                },
                                validator: FormValidators.per100Calories,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: VitaTextField(
                                      label: 'Protein (g)',
                                      controller: _per100ProteinController,
                                      hintText: '0',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      enabled: !isBusy,
                                      onChanged: (v) {
                                        final notifier = ref.read(
                                          mealFormProvider(_args).notifier,
                                        );
                                        notifier.setPer100ProteinText(v);
                                        _syncAllFromState(
                                          ref.read(mealFormProvider(_args)),
                                        );
                                      },
                                      validator: (v) =>
                                          FormValidators.per100Macro(
                                        v,
                                        label: 'Protein',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: VitaTextField(
                                      label: 'Carbs (g)',
                                      controller: _per100CarbsController,
                                      hintText: '0',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      enabled: !isBusy,
                                      onChanged: (v) {
                                        final notifier = ref.read(
                                          mealFormProvider(_args).notifier,
                                        );
                                        notifier.setPer100CarbsText(v);
                                        _syncAllFromState(
                                          ref.read(mealFormProvider(_args)),
                                        );
                                      },
                                      validator: (v) =>
                                          FormValidators.per100Macro(
                                        v,
                                        label: 'Carbs',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: VitaTextField(
                                      label: 'Fat (g)',
                                      controller: _per100FatController,
                                      hintText: '0',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      enabled: !isBusy,
                                      onChanged: (v) {
                                        final notifier = ref.read(
                                          mealFormProvider(_args).notifier,
                                        );
                                        notifier.setPer100FatText(v);
                                        _syncAllFromState(
                                          ref.read(mealFormProvider(_args)),
                                        );
                                      },
                                      validator: (v) =>
                                          FormValidators.per100Macro(
                                        v,
                                        label: 'Fat',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              VitaCard(
                                semanticLabel: 'Total for this meal',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Total for this meal',
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      state.parsedAmount != null &&
                                              MealNutritionScaler.isValidAmount(
                                                state.parsedAmount!,
                                              )
                                          ? MealNutritionScaler
                                              .formatTotalSummary(
                                              amount: state.parsedAmount!,
                                              unit: state.quantityUnit,
                                              totals: state.liveTotals,
                                            )
                                          : 'Enter a valid amount above to calculate totals.',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else ...[
                              VitaTextField(
                                label: 'Calories (kcal)',
                                controller: _caloriesController,
                                hintText: 'e.g. 450',
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                enabled: !isBusy,
                                onChanged: (v) => ref
                                    .read(mealFormProvider(_args).notifier)
                                    .setCaloriesText(v),
                                validator: FormValidators.mealCalories,
                              ),
                              const SizedBox(height: 12),
                              Row(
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
                                          .read(
                                            mealFormProvider(_args).notifier,
                                          )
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
                                          .read(
                                            mealFormProvider(_args).notifier,
                                          )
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
                                          .read(
                                            mealFormProvider(_args).notifier,
                                          )
                                          .setFatText(v),
                                      validator: (v) => FormValidators.mealMacroG(
                                        v,
                                        label: 'Fat',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
