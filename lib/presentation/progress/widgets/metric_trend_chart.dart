import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/vita_card.dart';
import '../../../core/widgets/vita_chip.dart';
import '../progress_view_model.dart';

/// Secondary chart card switching between daily Calories and Workout minutes.
class MetricTrendChartCard extends StatelessWidget {
  const MetricTrendChartCard({
    super.key,
    required this.points,
    required this.range,
    required this.metric,
    required this.calorieGoal,
    required this.onMetricChanged,
  });

  final List<DailyProgressPoint> points;
  final ProgressRange range;
  final ProgressMetric metric;
  final int calorieGoal;
  final ValueChanged<ProgressMetric> onMetricChanged;

  static final DateFormat _tooltipFormat = DateFormat('EEE d MMM');
  static final DateFormat _monthTickFormat = DateFormat('d/M');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCalories = metric == ProgressMetric.calories;

    final values = points
        .map((p) => (isCalories ? p.calories : p.workoutMinutes).toDouble())
        .toList();
    final dataMax = values.isEmpty ? 0.0 : values.reduce(math.max);
    final goalRef = isCalories ? calorieGoal.toDouble() : 0.0;
    final rawMax = math.max(dataMax, goalRef);
    final maxY = rawMax <= 0
        ? (isCalories ? 2000.0 : 60.0)
        : (rawMax * 1.15).ceilToDouble();
    final interval = (maxY / 4).clamp(1.0, double.infinity);

    return VitaCard(
      semanticLabel: '${metric.label} trend chart',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ProgressMetric.values.map((m) {
              return VitaChip(
                label: m.label,
                selected: metric == m,
                onSelected: (_) => onMetricChanged(m),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: points.isEmpty
                ? const SizedBox.shrink()
                : LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: math.max(1, points.length - 1).toDouble(),
                      minY: 0,
                      maxY: maxY,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: colors.outline.withValues(alpha: 0.35),
                          strokeWidth: 1,
                        ),
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: isCalories && calorieGoal > 0
                            ? [
                                HorizontalLine(
                                  y: calorieGoal.toDouble(),
                                  color: colors.primary.withValues(alpha: 0.7),
                                  strokeWidth: 1.5,
                                  dashArray: [6, 4],
                                ),
                              ]
                            : const [],
                      ),
                      borderData: FlBorderData(show: false),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => colors.surfaceContainerHighest,
                          getTooltipItems: (spots) {
                            return spots.map((spot) {
                              final idx = spot.x.toInt();
                              if (idx < 0 || idx >= points.length) {
                                return null;
                              }
                              final dateText =
                                  _tooltipFormat.format(points[idx].date);
                              final unit = isCalories ? 'kcal' : 'min';
                              return LineTooltipItem(
                                '$dateText: ${spot.y.round()} $unit',
                                theme.textTheme.labelMedium!.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            }).toList();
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
                            reservedSize: 42,
                            interval: interval,
                            getTitlesWidget: (value, meta) => Text(
                              value.round().toString(),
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
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 ||
                                  idx >= points.length ||
                                  value != idx.toDouble()) {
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
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(
                            points.length,
                            (i) => FlSpot(i.toDouble(), values[i]),
                          ),
                          isCurved: points.length > 2,
                          preventCurveOverShooting: true,
                          color: colors.primary,
                          barWidth: 2.5,
                          dotData: FlDotData(
                            show: range == ProgressRange.week ||
                                points.length <= 1,
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            color: colors.primary.withValues(alpha: 0.12),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
