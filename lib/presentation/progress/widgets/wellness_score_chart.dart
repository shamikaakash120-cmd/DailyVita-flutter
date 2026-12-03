import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/vita_card.dart';
import '../progress_view_model.dart';

/// Bar chart card displaying daily Wellness Scores across the selected range.
class WellnessScoreChartCard extends StatelessWidget {
  const WellnessScoreChartCard({
    super.key,
    required this.points,
    required this.range,
    required this.averageScore,
  });

  final List<DailyProgressPoint> points;
  final ProgressRange range;
  final int averageScore;

  static final DateFormat _tooltipFormat = DateFormat('EEE d MMM');
  static final DateFormat _monthTickFormat = DateFormat('d/M');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final periodLabel = range == ProgressRange.week ? 'week' : 'month';

    return VitaCard(
      semanticLabel:
          'Wellness score chart, average $averageScore this $periodLabel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Wellness Score',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Goal: 80',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: points.isEmpty
                ? const SizedBox.shrink()
                : BarChart(
                    BarChartData(
                      minY: 0,
                      maxY: 100,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 25,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: colors.outline.withValues(alpha: 0.35),
                          strokeWidth: 1,
                        ),
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: 80,
                            color: colors.primary.withValues(alpha: 0.7),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                          ),
                        ],
                      ),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => colors.surfaceContainerHighest,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            if (groupIndex < 0 || groupIndex >= points.length) {
                              return null;
                            }
                            final point = points[groupIndex];
                            final dateText = _tooltipFormat.format(point.date);
                            final scoreText = point.hasData
                                ? '${point.wellnessScore}'
                                : 'No data';
                            return BarTooltipItem(
                              '$dateText: $scoreText',
                              theme.textTheme.labelMedium!.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: 25,
                            getTitlesWidget: (value, meta) => Text(
                              value.toInt().toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= points.length) {
                                return const SizedBox.shrink();
                              }
                              final date = points[idx].date;
                              if (range == ProgressRange.week) {
                                const letters = [
                                  'M',
                                  'T',
                                  'W',
                                  'T',
                                  'F',
                                  'S',
                                  'S',
                                ];
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    letters[date.weekday - 1],
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                );
                              }
                              // Month: show every 5th date + last day
                              if (idx % 5 != 0 && idx != points.length - 1) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  _monthTickFormat.format(date),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 10,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(points.length, (i) {
                        final point = points[i];
                        final isToday = i == points.length - 1;
                        final barColor = !point.hasData
                            ? Colors.transparent
                            : (isToday
                                ? colors.primary
                                : colors.primary.withValues(alpha: 0.45));
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: point.hasData
                                  ? point.wellnessScore.toDouble()
                                  : 0,
                              width: range == ProgressRange.week ? 18 : 6,
                              color: barColor,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
