import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';

/// Habits & Hydration tab for water, sleep, and daily streaks.
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Habits'),
      body: Padding(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        child: VitaCard(
          child: Row(
            children: [
              Icon(Icons.water_drop, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hydration & Sleep',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Water goal: ${AppConstants.defaultDailyWaterMlGoal} ml • Sleep: ${AppConstants.defaultDailySleepHoursGoal} hrs.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
