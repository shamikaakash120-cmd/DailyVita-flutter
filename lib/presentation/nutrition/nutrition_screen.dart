import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';

/// Nutrition tab for daily meals and calorie tracking.
class NutritionScreen extends StatelessWidget {
  const NutritionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Nutrition Log'),
      body: Padding(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        child: VitaCard(
          child: Row(
            children: [
              Icon(Icons.restaurant, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Nutrition & Meals',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Daily target: ${AppConstants.defaultDailyCalorieGoal} kcal.',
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
