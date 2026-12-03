import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../providers/wellness_providers.dart';
import '../dashboard/dashboard_view_model.dart';
import '../dashboard/widgets/dashboard_skeleton.dart';
import '../dashboard/widgets/staggered_reveal.dart';
import 'habits_view_model.dart';
import 'widgets/habit_history_sheet.dart';
import 'widgets/sleep_log_sheet.dart';

/// Habits & Hydration tab for water intake, sleep, daily habit streaks, and mood link.
class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  Future<void> _onAddWater(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final result = await ref.read(habitsActionsProvider).addWaterGlass();
    if (!context.mounted || result == null) return;

    result.when(
      success: (logId) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Added 1 glass of water'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () =>
                    ref.read(habitsActionsProvider).deleteWaterLog(logId),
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

  Future<void> _onRemoveWater(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final result = await ref.read(habitsActionsProvider).removeLatestGlass();
    if (!context.mounted || result == null) return;

    result.when(
      success: (affectedId) {
        if (affectedId == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Removed 1 glass of water'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () =>
                    ref.read(habitsActionsProvider).addWaterGlass(),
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

  Future<void> _openSleepSheet(
    BuildContext context,
    WidgetRef ref,
    HabitsState state,
  ) async {
    final existing = state.sleepLog;
    final res = await showModalBottomSheet<SleepLogResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SleepLogSheet(
        initialHours: existing?.hours ?? 7.5,
        initialDate: existing?.loggedAt,
        hasExisting: existing != null,
      ),
    );
    if (res == null || !context.mounted) return;

    final actions = ref.read(habitsActionsProvider);
    if (res.deleted && existing != null) {
      await actions.deleteSleep(existing.id);
      return;
    }

    if (res.hours != null && res.date != null) {
      await actions.saveSleep(hours: res.hours!, date: res.date!);
    }
  }

  void _openHabitHistory(BuildContext context, HabitSummary habit) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => HabitHistorySheet(habit: habit),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final habitsAsync = ref.watch(habitsStateProvider);
    final streak = ref.watch(streakProvider).value;
    final streakDays = streak?.currentStreak ?? 0;

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Habits'),
      body: habitsAsync.when(
        loading: () => const DashboardSkeleton(),
        error: (error, _) => VitaErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(habitsStateProvider),
        ),
        data: (state) => RefreshIndicator(
          onRefresh: () => ref.read(habitsActionsProvider).syncNow(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  label: '$streakDays-day streak',
                  child: Chip(
                    avatar: Icon(
                      Icons.track_changes_outlined,
                      size: 18,
                      color: colors.primary,
                    ),
                    label: Text('$streakDays-day streak'),
                    backgroundColor: colors.primaryContainer,
                    side: BorderSide(color: colors.outline, width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 0,
                child: _WaterCard(
                  state: state,
                  onAddGlass: () => _onAddWater(context, ref),
                  onRemoveGlass: () => _onRemoveWater(context, ref),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 1,
                child: _SleepCard(
                  state: state,
                  onLogSleep: () => _openSleepSheet(context, ref, state),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 2,
                child: _DailyHabitsCard(
                  habits: state.habits,
                  onTapHabit: (h) => _openHabitHistory(context, h),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 3,
                child: VitaCard(
                  onTap: () => context.push('/mood'),
                  semanticLabel: 'Open mood journal',
                  child: Row(
                    children: [
                      Icon(Icons.mood_outlined, color: colors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Open mood journal',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.state,
    required this.onAddGlass,
    required this.onRemoveGlass,
  });

  final HabitsState state;
  final VoidCallback onAddGlass;
  final VoidCallback onRemoveGlass;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final goal = state.waterGoal;
    final glasses = state.waterGlasses;

    return VitaCard(
      semanticLabel: 'Water $glasses of $goal glasses',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Water today',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (state.isWaterGoalReached) ...[
                const SizedBox(width: 8),
                Text(
                  'Goal reached',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$glasses of $goal glasses',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (goal > 0 && goal <= 12)
            Row(
              children: List.generate(goal, (index) {
                final filled = index < glasses;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < goal - 1 ? 4 : 0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: 12,
                      decoration: BoxDecoration(
                        color:
                            filled ? colors.primary : colors.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                );
              }),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: goal <= 0 ? 0.0 : (glasses / goal).clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: colors.primaryContainer,
                color: colors.primary,
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: VitaButton(
                  label: '+ 1 glass',
                  onPressed: onAddGlass,
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                enabled: glasses > 0,
                label: 'Remove one glass of water',
                child: OutlinedButton(
                  onPressed: glasses > 0 ? onRemoveGlass : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      AppConstants.minTouchTarget,
                      AppConstants.minTouchTarget,
                    ),
                  ),
                  child: const Text('-'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({
    required this.state,
    required this.onLogSleep,
  });

  final HabitsState state;
  final VoidCallback onLogSleep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final formatted =
        DashboardViewModel.formatSleepDuration(state.sleepLog?.hours);

    return VitaCard(
      semanticLabel: 'Sleep last night: $formatted',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sleep last night',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatted,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Goal: ${state.sleepGoal.toStringAsFixed(1)}h',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          VitaButton(
            label: 'Log sleep',
            variant: VitaButtonVariant.outlined,
            onPressed: onLogSleep,
          ),
        ],
      ),
    );
  }
}

class _DailyHabitsCard extends StatelessWidget {
  const _DailyHabitsCard({
    required this.habits,
    required this.onTapHabit,
  });

  final List<HabitSummary> habits;
  final ValueChanged<HabitSummary> onTapHabit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daily habits',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...habits.map((habit) {
            return Semantics(
              button: true,
              label:
                  '${habit.title}, ${habit.doneToday ? 'completed' : 'not completed'}, ${habit.streakDays} days streak',
              child: InkWell(
                onTap: () => onTapHabit(habit),
                borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppConstants.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: habit.doneToday
                                ? colors.primary
                                : Colors.transparent,
                            border: Border.all(
                              color: habit.doneToday
                                  ? colors.primary
                                  : colors.outline,
                              width: 2,
                            ),
                          ),
                          child: habit.doneToday
                              ? Icon(
                                  Icons.check,
                                  size: 16,
                                  color: colors.onPrimary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            habit.title,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${habit.streakDays} days',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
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
