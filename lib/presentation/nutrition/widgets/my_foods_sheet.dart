import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/vita_button.dart';
import '../../../core/widgets/vita_empty_state.dart';
import '../../../core/widgets/vita_text_field.dart';
import '../../../data/local/app_database.dart';
import '../../../domain/meal_nutrition_scaler.dart';
import '../../../providers/app_providers.dart';

/// Modal bottom sheet to browse, create, edit, favorite, and delete My Foods.
class MyFoodsSheet extends ConsumerWidget {
  const MyFoodsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foodsAsync = ref.watch(customFoodsStreamProvider);
    final repo = ref.watch(customFoodRepositoryProvider);
    final userId = ref.watch(currentUserIdProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppConstants.pagePadding,
            right: AppConstants.pagePadding,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'My Foods',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: userId == null
                        ? null
                        : () => _openEditor(context, ref, userId: userId),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New food'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: foodsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text(e.toString())),
                  data: (foods) {
                    if (foods.isEmpty) {
                      return VitaEmptyState(
                        icon: Icons.star_border_rounded,
                        title: 'No custom foods yet',
                        message:
                            'Save your favorite recipes or foods with per-100 values for quick logging.',
                        actionLabel: 'Add custom food',
                        onAction: userId == null
                            ? null
                            : () => _openEditor(context, ref, userId: userId),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: foods.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final food = foods[index];
                        final unitLabel =
                            food.unit == MealQuantityUnit.serving
                                ? 'per serving'
                                : 'per 100 ${food.unit.name}';
                        return ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          onTap: () => _openEditor(
                            context,
                            ref,
                            userId: food.userId,
                            existing: food,
                          ),
                          leading: IconButton(
                            tooltip: food.isFavorite
                                ? 'Remove favorite'
                                : 'Mark favorite',
                            onPressed: () => repo.toggleFavorite(food),
                            icon: Icon(
                              food.isFavorite
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: food.isFavorite
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                          title: Text(
                            food.name,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${food.caloriesPer100.round()} kcal $unitLabel • '
                            'Default ${food.unit.formatAmount(food.defaultAmount)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete food',
                            icon: Icon(
                              Icons.delete_outline,
                              color: colors.error,
                            ),
                            onPressed: () async {
                              final res = await repo.deleteCustomFood(food.id);
                              if (!context.mounted) return;
                              res.when(
                                success: (_) {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text('Deleted "${food.name}"'),
                                        action: SnackBarAction(
                                          label: 'Undo',
                                          onPressed: () =>
                                              repo.restoreCustomFood(food.id),
                                        ),
                                      ),
                                    );
                                },
                                failure: (err) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(err.message)),
                                  );
                                },
                              );
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    required String userId,
    CustomFood? existing,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CustomFoodEditorSheet(
        userId: userId,
        existing: existing,
      ),
    );
  }
}

class _CustomFoodEditorSheet extends ConsumerStatefulWidget {
  const _CustomFoodEditorSheet({
    required this.userId,
    this.existing,
  });

  final String userId;
  final CustomFood? existing;

  @override
  ConsumerState<_CustomFoodEditorSheet> createState() =>
      _CustomFoodEditorSheetState();
}

class _CustomFoodEditorSheetState
    extends ConsumerState<_CustomFoodEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _calController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;
  late final TextEditingController _amountController;
  late MealQuantityUnit _unit;
  late bool _isFavorite;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _calController = TextEditingController(
      text: e != null ? _fmt(e.caloriesPer100) : '',
    );
    _proteinController = TextEditingController(
      text: e != null ? _fmt(e.proteinPer100) : '0',
    );
    _carbsController = TextEditingController(
      text: e != null ? _fmt(e.carbsPer100) : '0',
    );
    _fatController = TextEditingController(
      text: e != null ? _fmt(e.fatPer100) : '0',
    );
    _amountController = TextEditingController(
      text: e != null ? _fmt(e.defaultAmount) : '100',
    );
    _unit = e?.unit ?? MealQuantityUnit.g;
    _isFavorite = e?.isFavorite ?? false;
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  @override
  void dispose() {
    _nameController.dispose();
    _calController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final name = _nameController.text;
    final cal = double.tryParse(_calController.text.trim()) ?? -1;
    final protein = double.tryParse(_proteinController.text.trim()) ?? 0;
    final carbs = double.tryParse(_carbsController.text.trim()) ?? 0;
    final fat = double.tryParse(_fatController.text.trim()) ?? 0;
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;

    final repo = ref.read(customFoodRepositoryProvider);
    final res = widget.existing == null
        ? await repo.addCustomFood(
            userId: widget.userId,
            name: name,
            caloriesPer100: cal,
            proteinPer100: protein,
            carbsPer100: carbs,
            fatPer100: fat,
            defaultAmount: amount,
            unit: _unit,
            isFavorite: _isFavorite,
          )
        : await repo.updateCustomFood(
            existing: widget.existing!,
            name: name,
            caloriesPer100: cal,
            proteinPer100: protein,
            carbsPer100: carbs,
            fatPer100: fat,
            defaultAmount: amount,
            unit: _unit,
            isFavorite: _isFavorite,
          );

    if (!mounted) return;
    setState(() => _saving = false);

    res.when(
      success: (_) => Navigator.of(context).pop(),
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perLabel = _unit == MealQuantityUnit.serving
        ? 'per serving'
        : 'per 100 ${_unit.name}';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppConstants.pagePadding,
        16,
        AppConstants.pagePadding,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existing == null ? 'New custom food' : 'Edit food',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Favorite',
                  onPressed: () => setState(() => _isFavorite = !_isFavorite),
                  icon: Icon(
                    _isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            VitaTextField(
              controller: _nameController,
              label: 'Food name',
              hintText: 'e.g. Homemade Oats',
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.length < 2 || t.length > 60) {
                  return 'Enter 2 to 60 characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VitaTextField(
                    controller: _amountController,
                    label: 'Default amount',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final parsed = double.tryParse(v?.trim() ?? '');
                      if (parsed == null || parsed <= 0 || parsed > 5000) {
                        return 'Above 0, max 5000';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<MealQuantityUnit>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: MealQuantityUnit.values
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(u.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _unit = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            VitaTextField(
              controller: _calController,
              label: 'Calories ($perLabel)',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final parsed = double.tryParse(v?.trim() ?? '');
                if (parsed == null || parsed < 0 || parsed > 1000) {
                  return '0 to 1000 kcal';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VitaTextField(
                    controller: _proteinController,
                    label: 'Protein (g)',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: _validateMacro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VitaTextField(
                    controller: _carbsController,
                    label: 'Carbs (g)',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: _validateMacro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VitaTextField(
                    controller: _fatController,
                    label: 'Fat (g)',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: _validateMacro,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            VitaButton(
              label: widget.existing == null ? 'Save food' : 'Update food',
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  String? _validateMacro(String? v) {
    final parsed = double.tryParse(v?.trim() ?? '');
    if (parsed == null || parsed < 0 || parsed > 1000) {
      return '0-1000';
    }
    return null;
  }
}
