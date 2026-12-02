import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

/// Placeholder route screen for creating or editing a workout.
class WorkoutFormScreen extends StatelessWidget {
  const WorkoutFormScreen({super.key, this.workoutId});

  final String? workoutId;

  @override
  Widget build(BuildContext context) {
    final isEditing = workoutId != null;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Workout' : 'New Workout'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.pagePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isEditing ? 'Edit Workout ($workoutId)' : 'New Workout',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Workout form and exercise builder will appear here.',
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
