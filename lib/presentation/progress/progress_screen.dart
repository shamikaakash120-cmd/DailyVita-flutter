import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/units_formatter.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../domain/services/badge_service.dart';
import '../../domain/services/celebration_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/wellness_providers.dart';
import '../dashboard/widgets/dashboard_skeleton.dart';
import '../dashboard/widgets/staggered_reveal.dart';
import '../widgets/celebration_overlay.dart';
import 'progress_view_model.dart';
import 'widgets/badges_card.dart';
import 'widgets/metric_trend_chart.dart';
import 'widgets/weekly_summary_card.dart';
import 'widgets/weight_trend_chart.dart';
import 'widgets/wellness_score_chart.dart';

/// Progress tab for wellness trends, personal bests, and achievement badges.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  final Set<String> _handledUnlockIds = <String>{};
  bool _showingDialog = false;

  Future<void> _announceNewBadges(List<BadgeProgress> newBadges) async {
    if (_showingDialog) return;
    final pending = newBadges
        .where((b) => !_handledUnlockIds.contains(b.id))
        .toList();
    if (pending.isEmpty) return;

    _showingDialog = true;
    for (final badge in pending) {
      _handledUnlockIds.add(badge.id);
    }

    try {
      final shouldCelebrate = await ref
          .read(celebrationServiceProvider)
          .consumeIfEligible(CelebrationEvent.newBadge);
      if (shouldCelebrate && mounted) {
        CelebrationOverlay.show(context);
      }
      await ref
          .read(progressActionsProvider)
          .markBadgesAnnounced(pending.map((b) => b.id).toList());
      for (final badge in pending) {
        if (!mounted) break;
        await showBadgeUnlockDialog(context, badge);
      }
    } finally {
      _showingDialog = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final progressAsync = ref.watch(progressStateProvider);
    final weeklySummary = ref.watch(weeklySummaryProvider).value;
    final units = ref.watch(unitsProvider);
    final weightUnit = units.weightUnit;
    final distanceUnit = units.distanceUnit;

    ref.listen<AsyncValue<ProgressState>>(progressStateProvider, (_, next) {
      final data = next.value;
      if (data != null && data.newlyUnlockedBadges.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _announceNewBadges(data.newlyUnlockedBadges);
        });
      }
    });

    // Also handle initial data emission if already loaded on first build.
    final initialData = progressAsync.value;
    if (initialData != null && initialData.newlyUnlockedBadges.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _announceNewBadges(initialData.newlyUnlockedBadges);
      });
    }

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Progress'),
      body: progressAsync.when(
        loading: () => const DashboardSkeleton(),
        error: (error, _) => VitaErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(progressStateProvider),
        ),
        data: (state) {
          if (!state.hasAnyData) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: VitaEmptyState(
                  icon: Icons.insights_outlined,
                  title: 'No progress data yet',
                  message: 'Log your meals, water, sleep, or workouts to see trends and earn badges.',
                  actionLabel: 'Go to Dashboard',
                  onAction: () => context.go('/home'),
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.read(progressActionsProvider).syncNow(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ProgressRange.values.map((r) {
                    return VitaChip(
                      label: r.label,
                      selected: state.range == r,
                      onSelected: (_) =>
                          ref.read(progressRangeProvider.notifier).setRange(r),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (weeklySummary != null) ...[
                  WeeklySummaryCard(summary: weeklySummary),
                  const SizedBox(height: 12),
                ],
                StaggeredReveal(
                  index: 0,
                  child: WellnessScoreChartCard(
                    points: state.points,
                    range: state.range,
                    averageScore: state.averageScore,
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 1,
                  child: MetricTrendChartCard(
                    points: state.points,
                    range: state.range,
                    metric: state.metric,
                    calorieGoal: state.calorieGoal,
                    onMetricChanged: (m) =>
                        ref.read(progressMetricProvider.notifier).setMetric(m),
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 2,
                  child: WeightTrendChartCard(
                    entries: state.weightEntries,
                    weightUnit: weightUnit,
                    goalType: state.goalType,
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 2,
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Best streak',
                          value: '${state.bestStreak}',
                          caption: state.bestStreak == 1 ? 'day' : 'days',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Heaviest lift',
                          value: state.heaviestLift == null
                              ? '—'
                              : UnitsFormatter.formatWeight(
                                  state.heaviestLift!.weightKg,
                                  weightUnit,
                                ),
                          caption:
                              state.heaviestLift?.exerciseName ??
                              'No lifts logged',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 3,
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Workouts this period',
                          value: '${state.workoutsInPeriod}',
                          caption: state.range == ProgressRange.week
                              ? 'last 7 days'
                              : 'last 30 days',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Average score',
                          value: '${state.averageScore}',
                          caption: 'of 100',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 4,
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Total distance',
                          value: UnitsFormatter.formatDistanceDecimal(
                            state.totalDistanceKm,
                            distanceUnit,
                          ),
                          caption: state.range == ProgressRange.week
                              ? 'last 7 days'
                              : 'last 30 days',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Longest distance',
                          value: state.longestDistance == null
                              ? '—'
                              : UnitsFormatter.formatDistanceDecimal(
                                  state.longestDistance!.distanceKm,
                                  distanceUnit,
                                ),
                          caption: state.longestDistance?.exerciseName ??
                              'No distance logged',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 5,
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Fastest pace',
                          value: state.fastestPace == null
                              ? '—'
                              : UnitsFormatter.formatPace(
                                  state.fastestPace!.distanceKm,
                                  state.fastestPace!.durationMin,
                                  distanceUnit,
                                ),
                          caption: state.fastestPace?.exerciseName ??
                              'Min 1 km required',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Most reps (bodyweight)',
                          value: state.mostBodyweightReps == null
                              ? '—'
                              : '${state.mostBodyweightReps!.reps}',
                          caption: state.mostBodyweightReps?.exerciseName ??
                              'No bodyweight sets',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredReveal(
                  index: 6,
                  child: BadgesCard(badges: state.badges),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      semanticLabel: '$label: $value $caption',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
