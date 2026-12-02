import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

/// Placeholder route screen for creating or editing a meal entry.
class MealFormScreen extends StatelessWidget {
  const MealFormScreen({super.key, this.mealId});

  final String? mealId;

  @override
  Widget build(BuildContext context) {
    final isEditing = mealId != null;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Meal' : 'New Meal'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.pagePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isEditing ? 'Edit Meal ($mealId)' : 'New Meal',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Meal logging and macro breakdown form will appear here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
