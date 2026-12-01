import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/vita_card.dart';

/// Mood Journal screen for daily emotional check-ins.
class MoodScreen extends StatelessWidget {
  const MoodScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Mood Journal')),
      body: Padding(
        padding: const EdgeInsets.all(AppConstants.pagePadding),
        child: VitaCard(
          child: Row(
            children: [
              Icon(Icons.mood, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Daily Check-in',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Track how you feel alongside your workouts and sleep.',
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
