import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/units_formatter.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../../domain/meal_planner_calculator.dart';
import '../../providers/app_providers.dart';
import '../profile/profile_view_model.dart';
import 'widgets/my_foods_sheet.dart';

/// Holds the currently selected date in [MealPlannerScreen].
class SelectedPlannerDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => AppDateUtils.startOfDay(DateTime.now());

  void setDate(DateTime date) {
    state = AppDateUtils.startOfDay(date);
  }
}

final NotifierProvider<SelectedPlannerDateNotifier, DateTime>
    selectedPlannerDateProvider =
    NotifierProvider<SelectedPlannerDateNotifier, DateTime>(
  SelectedPlannerDateNotifier.new,
);

/// Watches planned meals for the currently selected day in [MealPlannerScreen].
final StreamProvider<List<PlannedMeal>> plannerDayMealsProvider =
    StreamProvider<List<PlannedMeal>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final selectedDate = ref.watch(selectedPlannerDateProvider);
  if (userId == null) return Stream<List<PlannedMeal>>.value(const []);
  return ref
      .watch(plannedMealRepositoryProvider)
      .watchPlannedMealsForDay(userId, selectedDate);
});

/// Meal planner screen (`/food/plan`) with 7-day strip, goal comparison,
/// copy day, plan from yesterday, and one-tap logging.
class MealPlannerScreen extends ConsumerWidget {
  const MealPlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = AppDateUtils.startOfDay(DateTime.now());
    final selectedDate = ref.watch(selectedPlannerDateProvider);
    final plannedAsync = ref.watch(plannerDayMealsProvider);
    final goals = ref.watch(profileGoalsProvider).value;
    final weightUnit = ref.watch(unitsProvider).weightUnit;
    final userId = ref.watch(currentUserIdProvider);

    final weekDays = List<DateTime>.generate(
      7,
      (i) => today.add(Duration(days: i)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal Planner'),
        actions: [
          TextButton.icon(
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => const MyFoodsSheet(),
              );
            },
            icon: const Icon(Icons.star_outline_rounded, size: 18),
            label: const Text('My Foods'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/food/plan/new', extra: selectedDate),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Plan a meal'),
      ),
      body: Column(
        children: [
          _SevenDayStrip(
            days: weekDays,
            today: today,
            selectedDate: selectedDate,
            onSelect: (d) =>
                ref.read(selectedPlannerDateProvider.notifier).setDate(d),
          ),
          Expanded(
            child: plannedAsync.when(
              loading: () => const VitaLoader(message: 'Loading meal plan...'),
              error: (error, _) => VitaErrorView(
                message: error.toString(),
                onRetry: () => ref.invalidate(plannerDayMealsProvider),
              ),
              data: (meals) {
                final summary = MealPlannerCalculator.summarizeDay(
                  meals: meals,
                  goals: goals,
                );
                final grouped = <MealType, List<PlannedMeal>>{};
                for (final meal in meals) {
                  grouped.putIfAbsent(meal.mealType, () => []).add(meal);
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.pagePadding,
                    4,
                    AppConstants.pagePadding,
                    96,
                  ),
                  children: [
                    _PlannerDaySummaryCard(summary: summary),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: userId == null || meals.isEmpty
                              ? null
                              : () => _showCopyDayDialog(
                                    context,
                                    ref,
                                    userId: userId,
                                    sourceDay: selectedDate,
                                    weekDays: weekDays,
                                  ),
                          icon: const Icon(Icons.copy_outlined, size: 18),
                          label: const Text('Copy day'),
                        ),
                        OutlinedButton.icon(
                          onPressed: userId == null
                              ? null
                              : () => _planFromYesterday(
                                    context,
                                    ref,
                                    userId: userId,
                                    targetDay: selectedDate,
                                  ),
                          icon: const Icon(Icons.history_outlined, size: 18),
                          label: const Text("Plan from yesterday's meals"),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (meals.isEmpty)
                      VitaEmptyState(
                        icon: Icons.event_note_outlined,
                        title: 'Nothing planned for ${DateFormat('EEE, d MMM').format(selectedDate)}',
                        message:
                            'Add meals to plan your calories and macros ahead, or copy from yesterday.',
                        actionLabel: 'Plan a meal',
                        onAction: () => context.push(
                          '/food/plan/new',
                          extra: selectedDate,
                        ),
                      )
                    else
                      for (final type in MealType.values)
                        if ((grouped[type] ?? const []).isNotEmpty)
                          _PlannedMealSection(
                            type: type,
                            meals: grouped[type]!,
                            weightUnit: weightUnit,
                            onLogIt: (meal) => _logIt(context, ref, meal),
                            onTapMeal: (meal) =>
                                context.push('/food/plan/${meal.id}/edit'),
                            onDeleteMeal: (meal) =>
                                _deletePlannedMeal(context, ref, meal),
                          ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _logIt(
    BuildContext context,
    WidgetRef ref,
    PlannedMeal plannedMeal,
  ) async {
    final repo = ref.read(plannedMealRepositoryProvider);
    final res = await repo.logPlannedMeal(plannedMeal);
    if (!context.mounted) return;
    res.when(
      success: (logged) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Logged "${plannedMeal.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repo.undoLogPlannedMeal(logged),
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
  }

  Future<void> _deletePlannedMeal(
    BuildContext context,
    WidgetRef ref,
    PlannedMeal meal,
  ) async {
    final repo = ref.read(plannedMealRepositoryProvider);
    final res = await repo.deletePlannedMeal(meal.id);
    if (!context.mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Removed "${meal.name}" from plan'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repo.restorePlannedMeal(meal.id),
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
  }

  Future<void> _planFromYesterday(
    BuildContext context,
    WidgetRef ref, {
    required String userId,
    required DateTime targetDay,
  }) async {
    final yesterday = AppDateUtils.startOfDay(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    final mealRepo = ref.read(mealRepositoryProvider);
    final planRepo = ref.read(plannedMealRepositoryProvider);
    final sourceMeals = await mealRepo.getMealsForDay(userId, yesterday);
    if (!context.mounted) return;
    if (sourceMeals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No meals logged yesterday to copy.')),
      );
      return;
    }

    final res = await planRepo.planFromMeals(
      userId: userId,
      targetDay: targetDay,
      sourceMeals: sourceMeals,
    );
    if (!context.mounted) return;
    res.when(
      success: (count) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $count planned meal(s) from yesterday')),
        );
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      },
    );
  }

  Future<void> _showCopyDayDialog(
    BuildContext context,
    WidgetRef ref, {
    required String userId,
    required DateTime sourceDay,
    required List<DateTime> weekDays,
  }) async {
    final otherDays = weekDays
        .where((d) => !AppDateUtils.isSameDay(d, sourceDay))
        .toList();

    final choice = await showDialog<List<DateTime>>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            'Copy ${DateFormat('EEE, d MMM').format(sourceDay)} plan',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  leading: const Icon(Icons.date_range_outlined),
                  title: const Text('Copy to next 6 days'),
                  subtitle: const Text('Applies this plan to the rest of the week'),
                  onTap: () => Navigator.of(dialogContext).pop(
                    List<DateTime>.generate(
                      6,
                      (i) => sourceDay.add(Duration(days: i + 1)),
                    ),
                  ),
                ),
                const Divider(),
                for (final day in otherDays)
                  ListTile(
                    leading: const Icon(Icons.today_outlined),
                    title: Text(DateFormat('EEEE, d MMM').format(day)),
                    onTap: () => Navigator.of(dialogContext).pop([day]),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );

    if (choice == null || choice.isEmpty || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm copy'),
        content: Text(
          choice.length == 1
              ? 'Copy planned meals to ${DateFormat('EEE, d MMM').format(choice.first)}?'
              : 'Copy planned meals to the next ${choice.length} days?',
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

    final res = await ref.read(plannedMealRepositoryProvider).copyDayPlan(
          userId: userId,
          sourceDay: sourceDay,
          targetDays: choice,
        );
    if (!context.mounted) return;
    res.when(
      success: (count) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copied $count planned meal(s)')),
        );
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      },
    );
  }
}

class _SevenDayStrip extends StatelessWidget {
  const _SevenDayStrip({
    required this.days,
    required this.today,
    required this.selectedDate,
    required this.onSelect,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SizedBox(
      height: 80,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.pagePadding,
          vertical: 8,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final day = days[index];
          final isToday = AppDateUtils.isSameDay(day, today);
          final isSelected = AppDateUtils.isSameDay(day, selectedDate);

          return InkWell(
            onTap: () => onSelect(day),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? colors.primary
                    : (isToday ? colors.primaryContainer : colors.surface),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? colors.primary
                      : (isToday ? colors.primary : colors.outlineVariant),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isToday ? 'Today' : DateFormat('EEE').format(day),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isSelected
                          ? colors.onPrimary
                          : (isToday
                              ? colors.primary
                              : colors.onSurfaceVariant),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${day.day}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isSelected ? colors.onPrimary : colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlannerDaySummaryCard extends StatelessWidget {
  const _PlannerDaySummaryCard({required this.summary});

  final MealPlanDaySummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${summary.totalCalories} of ${summary.calorieGoal} kcal planned',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'P ${summary.totalProteinG.round()}g • '
                'C ${summary.totalCarbsG.round()}g • '
                'F ${summary.totalFatG.round()}g',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: summary.progress,
              minHeight: 8,
              backgroundColor: colors.primaryContainer,
              color: colors.primary,
            ),
          ),
          if (summary.goalHint != null) ...[
            const SizedBox(height: 8),
            Text(
              summary.goalHint!,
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

class _PlannedMealSection extends StatelessWidget {
  const _PlannedMealSection({
    required this.type,
    required this.meals,
    required this.weightUnit,
    required this.onLogIt,
    required this.onTapMeal,
    required this.onDeleteMeal,
  });

  final MealType type;
  final List<PlannedMeal> meals;
  final WeightUnit weightUnit;
  final ValueChanged<PlannedMeal> onLogIt;
  final ValueChanged<PlannedMeal> onTapMeal;
  final ValueChanged<PlannedMeal> onDeleteMeal;

  String get _sectionTitle => switch (type) {
        MealType.breakfast => 'Breakfast',
        MealType.lunch => 'Lunch',
        MealType.dinner => 'Dinner',
        MealType.snack => 'Snack',
      };

  String _formatTitle(PlannedMeal meal) {
    final amount = meal.quantityAmount;
    if (amount == null) return meal.name;
    final unit = meal.quantityUnit ?? MealQuantityUnit.g;
    final formatted = unit == MealQuantityUnit.g
        ? UnitsFormatter.formatFoodGrams(amount, weightUnit)
        : unit.formatAmount(amount);
    return '${meal.name}, $formatted';
  }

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
          for (final meal in meals)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Dismissible(
                key: ValueKey(meal.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colors.error,
                    borderRadius:
                        BorderRadius.circular(AppConstants.cardRadius),
                  ),
                  child: Icon(Icons.delete_outline, color: colors.onError),
                ),
                onDismissed: (_) => onDeleteMeal(meal),
                child: VitaCard(
                  onTap: () => onTapMeal(meal),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTitle(meal),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${meal.calories} kcal • '
                              'P ${meal.proteinG.round()}g, '
                              'C ${meal.carbsG.round()}g, '
                              'F ${meal.fatG.round()}g',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (meal.status == PlannedMealStatus.logged)
                        Chip(
                          label: const Text('Logged'),
                          avatar: Icon(
                            Icons.check_circle,
                            size: 16,
                            color: colors.primary,
                          ),
                        )
                      else
                        FilledButton.tonal(
                          onPressed: () => onLogIt(meal),
                          child: const Text('Log it'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
