import 'package:flutter/material.dart';

import '../../../core/widgets/vita_card.dart';
import '../../../domain/insight_service.dart';
import '../../widgets/weekly_sparkline.dart';

/// Full Weekly Summary card reused on [ProgressScreen] and [WeeklySummaryScreen].
class WeeklySummaryCard extends StatelessWidget {
  const WeeklySummaryCard({
    super.key,
    required this.summary,
  });

  final WeeklySummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (!summary.hasEnoughData) {
      return VitaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weekly summary',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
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

    final thisWeek = summary.thisWeek;
    final lastWeek = summary.lastWeek;
    final delta = summary.scoreDelta;

    return VitaCard(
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
                      'Weekly summary',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          'Avg score ${thisWeek.averageScore ?? 0}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (delta != null) ...[
                          const SizedBox(width: 8),
                          _DeltaBadge(delta: delta),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              WeeklySparkline(scores: summary.dailyScoresThisWeek),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _StatPill(
                label: 'Workouts',
                value:
                    '${thisWeek.workouts} (${thisWeek.totalWorkoutMinutes}m)',
                sub: lastWeek.daysWithData > 0
                    ? 'Last wk: ${lastWeek.workouts}'
                    : null,
              ),
              if (thisWeek.averageCalories != null)
                _StatPill(
                  label: 'Avg calories',
                  value: '${thisWeek.averageCalories} kcal',
                  sub: 'Goal: ${summary.calorieGoal}',
                ),
              if (thisWeek.averageWaterGlasses != null)
                _StatPill(
                  label: 'Avg water',
                  value:
                      '${thisWeek.averageWaterGlasses!.toStringAsFixed(1)} gl',
                  sub: '${thisWeek.waterGoalHitDays}/7 goal days',
                ),
              if (thisWeek.averageSleepHours != null)
                _StatPill(
                  label: 'Avg sleep',
                  value: InsightService.formatHoursMinutes(
                    thisWeek.averageSleepHours!,
                  ),
                  sub:
                      'Goal: ${InsightService.formatHoursMinutes(summary.sleepGoal)}',
                ),
              if (thisWeek.moodAverage != null)
                _StatPill(
                  label: 'Avg mood',
                  value: '${thisWeek.moodAverage!.toStringAsFixed(1)} / 5',
                ),
            ],
          ),
          if (summary.insights.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Insights',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final insight in summary.insights)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        insight,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Next step: ${summary.suggestion}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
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

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final IconData icon;
    final String text;
    if (delta > 0) {
      icon = Icons.arrow_upward_rounded;
      text = '+$delta vs last week';
    } else if (delta < 0) {
      icon = Icons.arrow_downward_rounded;
      text = '$delta vs last week';
    } else {
      icon = Icons.remove_rounded;
      text = 'Same as last week';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.onSurfaceVariant),
        const SizedBox(width: 2),
        Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    this.sub,
  });

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
