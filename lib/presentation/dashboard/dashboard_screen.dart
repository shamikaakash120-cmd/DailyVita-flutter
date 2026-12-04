import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/workout_templates.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_ring.dart';
import '../../domain/insight_service.dart';
import '../../domain/services/celebration_service.dart';
import '../../domain/weekly_plan_resolver.dart';
import '../../providers/app_providers.dart';
import '../../providers/wellness_providers.dart';
import '../widgets/celebration_overlay.dart';
import '../widgets/weekly_sparkline.dart';
import 'dashboard_view_model.dart';
import 'widgets/dashboard_skeleton.dart';
import 'widgets/staggered_reveal.dart';

/// Home dashboard displaying the daily Wellness Score, quick metrics, and workout CTA.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _onAddWater(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final result = await ref.read(dashboardActionsProvider).addWaterGlass();
    if (!context.mounted || result == null) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Added 1 glass of water'),
              duration: Duration(seconds: 2),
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

  void _checkDailyCelebrations(BuildContext context, WidgetRef ref, DashboardState state) {
    final celebrations = ref.read(celebrationServiceProvider);
    if (state.breakdown.total >= 80) {
      celebrations.consumeIfEligible(CelebrationEvent.wellnessScore80).then((ok) {
        if (ok && context.mounted) {
          CelebrationOverlay.show(context);
        }
      });
    }
    if (state.waterGoal > 0 && state.waterGlasses >= state.waterGoal) {
      celebrations.consumeIfEligible(CelebrationEvent.waterGoalMet).then((ok) {
        if (ok && context.mounted) {
          CelebrationOverlay.show(context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final defaultGreeting = DashboardViewModel.buildGreeting(
      user?.displayName ?? user?.email,
      DateTime.now(),
    );
    final dashboardAsync = ref.watch(dashboardStateProvider);
    final streak = ref.watch(streakProvider).value;
    final weeklySummaryAsync = ref.watch(weeklySummaryProvider);

    ref.listen<AsyncValue<DashboardState>>(dashboardStateProvider, (_, next) {
      final data = next.value;
      if (data != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) _checkDailyCelebrations(context, ref, data);
        });
      }
    });

    return Scaffold(
      appBar: DailyVitaAppBar(
        title: dashboardAsync.value?.greeting ?? defaultGreeting,
      ),
      body: dashboardAsync.when(
        loading: () => const DashboardSkeleton(),
        error: (error, _) => VitaErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(dashboardStateProvider),
        ),
        data: (state) => RefreshIndicator(
          onRefresh: () => ref.read(dashboardActionsProvider).syncNow(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              StaggeredReveal(
                index: 0,
                child: _WellnessSummaryCard(
                  state: state,
                  currentStreak: streak?.currentStreak ?? state.currentStreak,
                ),
              ),
              if (!state.hasAnyData) ...[
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 1,
                  child: _NewUserPromptCard(),
                ),
              ],
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 2,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _CaloriesCard(state: state)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _WaterCard(
                          state: state,
                          onAddGlass: () => _onAddWater(context, ref),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 3,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _SleepCard(state: state)),
                      const SizedBox(width: 12),
                      Expanded(child: _MoodCard(state: state)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 4,
                child: _TodayWorkoutCard(state: state),
              ),
              if (state.allDailyGoalsMet) ...[
                const SizedBox(height: 12),
                const _DayCompleteCard(),
              ],
              const SizedBox(height: 12),
              StaggeredReveal(
                index: 5,
                child: weeklySummaryAsync.hasError
                    ? VitaCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Could not load weekly summary.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(weeklySummaryProvider),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      )
                    : _YourWeekCard(summary: weeklySummaryAsync.value),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WellnessSummaryCard extends StatelessWidget {
  const _WellnessSummaryCard({
    required this.state,
    required this.currentStreak,
  });

  final DashboardState state;
  final int currentStreak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      semanticLabel:
          'Wellness Score ${state.breakdown.total} of 100, ${state.scoreLabel}, $currentStreak-day streak, Goal 80 today',
      child: Row(
        children: [
          VitaRing(
            value: state.breakdown.total,
            size: 120,
            strokeWidth: 12,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'VitaRing',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Wellness Score',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.scoreLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$currentStreak-day streak',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Goal: 80 today',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewUserPromptCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      semanticLabel: 'Log your first meal or workout to see your score',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Log your first meal or workout to see your score',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Everything saves offline first and syncs automatically.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          VitaButton(
            label: 'Log meal',
            icon: Icons.add,
            onPressed: () => context.push('/meals/new'),
          ),
        ],
      ),
    );
  }
}

class _CaloriesCard extends StatelessWidget {
  const _CaloriesCard({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final progress = state.calorieGoal <= 0
        ? 0.0
        : (state.caloriesConsumed / state.calorieGoal).clamp(0.0, 1.0);

    return VitaCard(
      onTap: () => context.go('/food'),
      semanticLabel:
          'Calories ${state.caloriesConsumed} of ${state.calorieGoal} kilocalories',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Calories',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${state.caloriesConsumed}',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            'of ${state.calorieGoal} kcal',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (state.nextPlannedMeal != null) ...[
            const SizedBox(height: 2),
            Text(
              'Next: ${state.nextPlannedMeal!.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: colors.primaryContainer,
              color: colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.state,
    required this.onAddGlass,
  });

  final DashboardState state;
  final VoidCallback onAddGlass;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      semanticLabel:
          'Water ${state.waterGlasses} of ${state.waterGoal} glasses',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Water',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${state.waterGlasses} / ${state.waterGoal}',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            'glasses',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            label: 'Add one glass of water',
            child: OutlinedButton(
              onPressed: onAddGlass,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(
                  double.infinity,
                  AppConstants.minTouchTarget,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('+ 1'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final formatted = DashboardViewModel.formatSleepDuration(state.sleepHours);

    return VitaCard(
      onTap: () => context.go('/habits'),
      semanticLabel: 'Sleep $formatted last night',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Sleep',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatted,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'last night',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final moodText = DashboardViewModel.formatMoodLabel(state.moodScore);

    return VitaCard(
      onTap: () => context.push('/mood'),
      semanticLabel: 'Mood $moodText, tap to log',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Mood',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              moodText,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'tap to log',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayWorkoutCard extends ConsumerWidget {
  const _TodayWorkoutCard({required this.state});

  final DashboardState state;

  Future<void> _startRoutine(
    BuildContext context,
    WidgetRef ref,
    dynamic routine,
  ) async {
    final repo = ref.read(routineRepositoryProvider);
    final exercises = await repo.getExercises(routine.userId, routine.id);
    final res = await repo.startWorkoutFromRoutine(routine, exercises);
    if (!context.mounted) return;
    res.when(
      success: (workoutId) => context.push('/workouts/$workoutId/session'),
      failure: (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err.message)),
      ),
    );
  }

  Future<void> _startWindDown(BuildContext context, WidgetRef ref) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final template = WorkoutTemplates.all.firstWhere(
      (t) => t.id == 'bedtime_wind_down',
      orElse: () => WorkoutTemplates.all.last,
    );
    final res = await ref
        .read(routineRepositoryProvider)
        .startWorkoutFromTemplate(userId, template);
    if (!context.mounted) return;
    res.when(
      success: (workoutId) => context.push('/workouts/$workoutId/session'),
      failure: (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err.message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final todayWorkout = state.todayWorkout;
    final plan = state.todayPlan;
    final missedRoutine = plan?.yesterdayMissedRoutine;

    final String title;
    final String? subtitle;
    final String buttonLabel;
    final IconData buttonIcon;
    final VoidCallback onPressed;

    if (todayWorkout != null) {
      title = todayWorkout.name;
      subtitle = '${todayWorkout.durationMin} min • ${todayWorkout.type.name}';
      buttonLabel = 'Start workout';
      buttonIcon = Icons.fitness_center;
      onPressed = () => context.push('/workouts/${todayWorkout.id}/session');
    } else if (plan?.kind == TodayPlanKind.plannedRoutine &&
        plan?.routine != null) {
      final routine = plan!.routine!;
      title = routine.name;
      subtitle = '${routine.durationMin} min • ${routine.type.name}';
      buttonLabel = 'Start workout';
      buttonIcon = Icons.play_arrow_outlined;
      onPressed = () => _startRoutine(context, ref, routine);
    } else if (plan?.kind == TodayPlanKind.restDay) {
      title = 'Rest & recovery day';
      subtitle = 'Light option: Bedtime Wind-Down (20 min)';
      buttonLabel = 'Start wind-down';
      buttonIcon = Icons.self_improvement_outlined;
      onPressed = () => _startWindDown(context, ref);
    } else if (plan?.kind == TodayPlanKind.noPlan) {
      title = 'No workout planned';
      subtitle = 'Assign routines to Monday–Sunday';
      buttonLabel = 'Plan your week';
      buttonIcon = Icons.calendar_view_week_outlined;
      onPressed = () => context.push('/workouts/plan');
    } else if (state.latestWorkout != null) {
      title = state.latestWorkout!.name;
      subtitle = null;
      buttonLabel = 'Start workout';
      buttonIcon = Icons.fitness_center;
      onPressed = () =>
          context.push('/workouts/${state.latestWorkout!.id}/session');
    } else {
      title = 'No workout yet';
      subtitle = null;
      buttonLabel = 'Start workout';
      buttonIcon = Icons.fitness_center;
      onPressed = () => context.push('/workouts/new');
    }

    return VitaCard(
      semanticLabel: "Today's workout: $title",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (missedRoutine != null) ...[
            ActionChip(
              avatar: Icon(
                Icons.replay_outlined,
                size: 16,
                color: colors.primary,
              ),
              label: Text(
                'Pick up where you left off: ${missedRoutine.name}',
              ),
              onPressed: () => _startRoutine(context, ref, missedRoutine),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            "Today's workout",
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          VitaButton(
            label: buttonLabel,
            icon: buttonIcon,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}


class _DayCompleteCard extends StatelessWidget {
  const _DayCompleteCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return VitaCard(
      child: Row(
        children: [
          Icon(Icons.celebration_outlined, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All daily goals complete!',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
                Text(
                  'You hit your calories, water, workout, sleep, and mood check-in today.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YourWeekCard extends StatelessWidget {
  const _YourWeekCard({required this.summary});

  final WeeklySummary? summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = summary;

    if (data == null || !data.hasEnoughData) {
      return VitaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your week',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Log a few days to unlock your weekly summary',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final delta = data.scoreDelta;
    final IconData deltaIcon;
    final String deltaText;
    if (delta == null) {
      deltaIcon = Icons.timeline_outlined;
      deltaText = '${data.thisWeek.daysWithData} day(s) logged';
    } else if (delta > 0) {
      deltaIcon = Icons.arrow_upward_rounded;
      deltaText = '+$delta vs last week';
    } else if (delta < 0) {
      deltaIcon = Icons.arrow_downward_rounded;
      deltaText = '$delta vs last week';
    } else {
      deltaIcon = Icons.remove_rounded;
      deltaText = 'Same as last week';
    }

    return VitaCard(
      onTap: () => context.push('/weekly-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your week',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          'Avg ${data.thisWeek.averageScore ?? 0}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          deltaIcon,
                          size: 14,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            deltaText,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              WeeklySparkline(scores: data.dailyScoresThisWeek),
            ],
          ),
          if (data.insights.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              data.insights.first,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/weekly-summary'),
              child: const Text('See all'),
            ),
          ),
        ],
      ),
    );
  }
}
