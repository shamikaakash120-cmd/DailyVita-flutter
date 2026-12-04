import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/units_formatter.dart';
import '../../../core/widgets/vita_card.dart';
import '../../../data/local/app_database.dart';
import '../../../domain/goal_calculator.dart';

/// Line chart card displaying body weight entries over the selected range.
class WeightTrendChartCard extends StatelessWidget {
  const WeightTrendChartCard({
    super.key,
    required this.entries,
    required this.weightUnit,
    this.goalType,
  });

  final List<BodyMetric> entries;
  final WeightUnit weightUnit;
  final GoalType? goalType;

  static final DateFormat _tickFormat = DateFormat('d/M');
  static final DateFormat _tooltipFormat = DateFormat('EEE d MMM');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hint = goalType?.chartHint ?? 'Goal: Track weight';

    return VitaCard(
      semanticLabel: 'Weight trend chart, $hint, ${entries.length} entries',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weight',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                hint,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Text(
                  'No weight entries in this range',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 180,
              child: _buildChart(context),
            ),
        ],
      ),
    );
  }

  Widget _buildChart(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final values = entries
        .map((e) => UnitsFormatter.kgToDisplay(e.weightKg, weightUnit))
        .toList(growable: false);

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final isSingle = entries.length == 1;
    final minY = isSingle ? (minVal - 2).floorToDouble() : (minVal - 2).floorToDouble();
    final maxY = isSingle ? (maxVal + 2).ceilToDouble() : (maxVal + 2).ceilToDouble();

    final spots = [
      for (var i = 0; i < entries.length; i++) FlSpot(i.toDouble(), values[i]),
    ];

    return LineChart(
      LineChartData(
        minX: isSingle ? -0.5 : 0,
        maxX: isSingle ? 0.5 : (entries.length - 1).toDouble(),
        minY: minY,
        maxY: maxY == minY ? minY + 4 : maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) => FlLine(
            color: colors.outlineVariant.withValues(alpha: 0.4),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) => Text(
                value.toStringAsFixed(0),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: entries.length <= 4
                  ? 1
                  : (entries.length / 4).ceilToDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 ||
                    index >= entries.length ||
                    (value - index).abs() > 0.1) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _tickFormat.format(entries[index].loggedAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
              final idx = spot.spotIndex;
              final entry = entries[idx];
              final formatted = UnitsFormatter.formatWeight(
                entry.weightKg,
                weightUnit,
              );
              return LineTooltipItem(
                '${_tooltipFormat.format(entry.loggedAt)}\n$formatted',
                TextStyle(
                  color: colors.onInverseSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: entries.length > 2,
            color: colors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: colors.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}
