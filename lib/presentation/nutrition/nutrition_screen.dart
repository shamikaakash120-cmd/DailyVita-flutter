import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/units_formatter.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../../domain/meal_planner_calculator.dart';
import '../../providers/app_providers.dart';
import 'nutrition_view_model.dart';

/// Nutrition tab displaying daily calorie/macro summary and grouped meal logs.
class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref,
    DateTime current,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null) {
      ref.read(selectedNutritionDateProvider.notifier).setDate(picked);
    }
  }

  Future<void> _copyYesterday(BuildContext context, WidgetRef ref) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;

    final mealRepo = ref.read(mealRepositoryProvider);
    final yesterday = AppDateUtils.startOfDay(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    final yesterdayMeals = await mealRepo.getMealsForDay(userId, yesterday);
    if (!context.mounted) return;

    if (yesterdayMeals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No meals logged yesterday to copy.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Copy yesterday’s meals?'),
        content: Text(
          'Add ${yesterdayMeals.length} meal(s) from yesterday to today?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Copy'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final res = await mealRepo.copyMealsToDay(
      userId: userId,
      sourceMeals: yesterdayMeals,
      targetDay: DateTime.now(),
    );
    if (!context.mounted) return;
    res.when(
      success: (createdIds) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Copied ${createdIds.length} meal(s) from yesterday',
              ),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => mealRepo.deleteMeals(createdIds),
              ),
            ),
          );
      },
      failure: (err) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      },
    );
  }

  Future<void> _logPlannedMeal(
    BuildContext context,
    WidgetRef ref,
    PlannedMeal meal,
  ) async {
    final repo = ref.read(plannedMealRepositoryProvider);
    final res = await repo.logPlannedMeal(meal);
    if (!context.mounted) return;
    res.when(
      success: (logged) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Logged "${meal.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repo.undoLogPlannedMeal(logged),
              ),
            ),
          );
      },
      failure: (err) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      },
    );
  }

  Future<void> _repeatMeal(
    BuildContext context,
    WidgetRef ref,
    Meal meal,
  ) async {
    final repo = ref.read(mealRepositoryProvider);
    final res = await repo.repeatMeal(meal);
    if (!context.mounted) return;
    res.when(
      success: (createdId) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Repeated "${meal.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repo.deleteMeal(createdId),
              ),
            ),
          );
      },
      failure: (err) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      },
    );
  }

  Future<void> _onDeleteMeal(
    BuildContext context,
    WidgetRef ref,
    Meal meal,
  ) async {
    final actions = ref.read(nutritionActionsProvider);
    final result = await actions.deleteMeal(meal.id);
    if (!context.mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted "${meal.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  actions.restoreMeal(meal.id);
                },
              ),
            ),
          );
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selectedDate = ref.watch(selectedNutritionDateProvider);
    final dayAsync = ref.watch(nutritionDayProvider);
    final weightUnit = ref.watch(unitsProvider).weightUnit;
    final todayPlanned =
        ref.watch(todayPlannedMealsStreamProvider).value ??
        const <PlannedMeal>[];
    final isToday = AppDateUtils.isSameDay(selectedDate, DateTime.now());
    final nextPlanned = isToday
        ? MealPlannerCalculator.nextUnloggedMeal(todayPlanned)
        : null;

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Nutrition'),
      floatingActionButton: Semantics(
        button: true,
        label: 'Add meal',
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/meals/new', extra: selectedDate),
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          icon: const Icon(Icons.add),
          label: const Text('Add meal'),
        ),
      ),
      body: Column(
        children: [
          _DateSelectorBar(
            dateLabel:
                (dayAsync.value ??
                        NutritionViewModel.buildState(
                          selectedDate: selectedDate,
                          meals: const [],
                          goals: null,
                        ))
                    .formattedDateLabel(),
            canGoNext: AppDateUtils.startOfDay(selectedDate)
                .isBefore(AppDateUtils.startOfDay(DateTime.now())),
            onPrevious: () =>
                ref.read(selectedNutritionDateProvider.notifier).previousDay(),
            onNext: () =>
                ref.read(selectedNutritionDateProvider.notifier).nextDay(),
            onPickDate: () => _pickDate(context, ref, selectedDate),
          ),
          Expanded(
            child: dayAsync.when(
              loading: () => const VitaLoader(message: 'Loading meals...'),
              error: (error, _) => VitaErrorView(
                message: error.toString(),
                onRetry: () => ref.invalidate(nutritionDayProvider),
              ),
              data: (state) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.pagePadding,
                    4,
                    AppConstants.pagePadding,
                    96,
                  ),
                  children: [
                    _DailyNutritionSummaryCard(
                      state: state,
                      weightUnit: weightUnit,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => context.push('/food/plan'),
                          icon: const Icon(
                            Icons.calendar_view_week_outlined,
                            size: 18,
                          ),
                          label: const Text('Meal plan'),
                        ),
                        if (isToday)
                          OutlinedButton.icon(
                            onPressed: () => _copyYesterday(context, ref),
                            icon: const Icon(Icons.copy_all_outlined, size: 18),
                            label: const Text('Copy yesterday'),
                          ),
                      ],
                    ),
                    if (nextPlanned != null) ...[
                      const SizedBox(height: 10),
                      _NextPlannedMealBanner(
                        meal: nextPlanned,
                        onLogIt: () =>
                            _logPlannedMeal(context, ref, nextPlanned),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (state.meals.isEmpty)
                      VitaEmptyState(
                        icon: Icons.restaurant_outlined,
                        title: 'No meals logged yet',
                        message: 'Log your breakfast, lunch, dinner, or snacks offline.',
                        actionLabel: 'Add meal',
                        onAction: () => context.push(
                          '/meals/new',
                          extra: state.selectedDate,
                        ),
                      )
                    else ...[
                      for (final type in MealType.values)
                        if ((state.groupedMeals[type] ?? const []).isNotEmpty)
                          _MealTypeSection(
                            type: type,
                            meals: state.groupedMeals[type]!,
                            weightUnit: weightUnit,
                            onTapMeal: (meal) =>
                                context.push('/meals/${meal.id}/edit'),
                            onRepeatMeal: (meal) =>
                                _repeatMeal(context, ref, meal),
                            onDeleteMeal: (meal) =>
                                _onDeleteMeal(context, ref, meal),
                          ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DateSelectorBar extends StatelessWidget {
  const _DateSelectorBar({
    required this.dateLabel,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
  });

  final String dateLabel;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.pagePadding,
        vertical: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Previous day',
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrevious,
          ),
          Semantics(
            button: true,
            label: 'Select date: $dateLabel',
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppConstants.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dateLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next day',
            icon: const Icon(Icons.chevron_right),
            onPressed: canGoNext ? onNext : null,
          ),
        ],
      ),
    );
  }
}

class _DailyNutritionSummaryCard extends StatelessWidget {
  const _DailyNutritionSummaryCard({
    required this.state,
    required this.weightUnit,
  });

  final NutritionDayState state;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final progress = state.calorieGoal <= 0
        ? 0.0
        : (state.totalCalories / state.calorieGoal).clamp(0.0, 1.0);
    final barColor = state.isOver110Percent ? colors.error : colors.primary;
    final balanceText = state.overCalories > 0
        ? '${state.overCalories} kcal over'
        : '${state.remainingCalories} kcal left';

    return VitaCard(
      semanticLabel:
          '${state.totalCalories} of ${state.calorieGoal} kilocalories, $balanceText',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${state.totalCalories} of ${state.calorieGoal} kcal',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                balanceText,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: state.overCalories > 0 ? colors.error : colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: colors.primaryContainer,
              color: barColor,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MacroTotal(
                  label: 'Protein',
                  grams: state.totalProteinG,
                  goalG: state.proteinGoalG,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroTotal(
                  label: 'Carbs',
                  grams: state.totalCarbsG,
                  goalG: state.carbsGoalG,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroTotal(
                  label: 'Fat',
                  grams: state.totalFatG,
                  goalG: state.fatGoalG,
                ),
              ),
            ],
          ),
          if (state.totalFoodGrams > 0) ...[
            const SizedBox(height: 10),
            Text(
              'Total food today: ${UnitsFormatter.formatFoodGrams(state.totalFoodGrams, weightUnit)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroTotal extends StatelessWidget {
  const _MacroTotal({
    required this.label,
    required this.grams,
    required this.goalG,
  });

  final String label;
  final double grams;
  final int goalG;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final formatted = grams == grams.roundToDouble()
        ? '${grams.toInt()}'
        : grams.toStringAsFixed(1);
    final progress = goalG <= 0 ? 0.0 : (grams / goalG).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$formatted / $goalG g',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: colors.primaryContainer,
            color: colors.primary,
          ),
        ),
      ],
    );
  }
}

class _NextPlannedMealBanner extends StatelessWidget {
  const _NextPlannedMealBanner({required this.meal, required this.onLogIt});

  final PlannedMeal meal;
  final VoidCallback onLogIt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      child: Row(
        children: [
          Icon(Icons.event_available_outlined, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next planned meal',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${meal.name} • ${meal.calories} kcal',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(onPressed: onLogIt, child: const Text('Log it')),
        ],
      ),
    );
  }
}

class _MealTypeSection extends StatelessWidget {
  const _MealTypeSection({
    required this.type,
    required this.meals,
    required this.weightUnit,
    required this.onTapMeal,
    required this.onRepeatMeal,
    required this.onDeleteMeal,
  });

  final MealType type;
  final List<Meal> meals;
  final WeightUnit weightUnit;
  final ValueChanged<Meal> onTapMeal;
  final ValueChanged<Meal> onRepeatMeal;
  final ValueChanged<Meal> onDeleteMeal;

  String _formatMealTitle(Meal meal) {
    final amount = meal.quantityAmount;
    if (amount == null) return meal.name;
    final unit = meal.quantityUnit ?? MealQuantityUnit.g;
    final formattedAmount = unit == MealQuantityUnit.g
        ? UnitsFormatter.formatFoodGrams(amount, weightUnit)
        : unit.formatAmount(amount);
    return '${meal.name}, $formattedAmount';
  }

  String get _sectionTitle => switch (type) {
    MealType.breakfast => 'Breakfast',
    MealType.lunch => 'Lunch',
    MealType.dinner => 'Dinner',
    MealType.snack => 'Snack',
  };

  String _formatNum(double value) => value == value.roundToDouble()
      ? '${value.toInt()}'
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _sectionTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          ...meals.map((meal) {
            final titleText = _formatMealTitle(meal);
            final macroLine =
                'P ${_formatNum(meal.proteinG)} g, C ${_formatNum(meal.carbsG)} g, F ${_formatNum(meal.fatG)} g • ${AppDateUtils.formatTime(meal.loggedAt)}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Dismissible(
                key: ValueKey(meal.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colors.error,
                    borderRadius: BorderRadius.circular(
                      AppConstants.cardRadius,
                    ),
                  ),
                  child: Icon(Icons.delete_outline, color: colors.onError),
                ),
                onDismissed: (_) => onDeleteMeal(meal),
                child: VitaCard(
                  onTap: () => onTapMeal(meal),
                  semanticLabel:
                      '$titleText, ${meal.calories} kcal, $macroLine',
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titleText,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              macroLine,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${meal.calories} kcal',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Repeat meal',
                        icon: const Icon(Icons.replay_outlined, size: 20),
                        onPressed: () => onRepeatMeal(meal),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
