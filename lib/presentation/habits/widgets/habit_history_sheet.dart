import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../habits_view_model.dart';

/// Modal bottom sheet showing the last 7 days as completion dots for a habit.
class HabitHistorySheet extends StatelessWidget {
  const HabitHistorySheet({
    super.key,
    required this.habit,
  });

  final HabitSummary habit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = DateTime.now();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              habit.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Last 7 days • ${habit.streakDays} day streak',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (index) {
                final day = today.subtract(Duration(days: 6 - index));
                final done = habit.last7Days[index];
                final dayLetter = DateFormat('E').format(day).substring(0, 1);

                return Semantics(
                  label:
                      '${DateFormat('EEEE').format(day)}: ${done ? 'completed' : 'not completed'}',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? colors.primary : colors.primaryContainer,
                        ),
                        child: done
                            ? Icon(
                                Icons.check,
                                size: 18,
                                color: colors.onPrimary,
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dayLetter,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
