import 'package:flutter/material.dart';

import 'vita_card.dart';

/// Reusable card highlighting the user's current and best wellness streaks
/// with a ring-style badge.
class VitaStreakCard extends StatelessWidget {
  const VitaStreakCard({
    super.key,
    required this.currentStreak,
    required this.bestStreak,
    this.onTap,
  });

  final int currentStreak;
  final int bestStreak;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return VitaCard(
      onTap: onTap,
      semanticLabel:
          '$currentStreak day streak, best streak $bestStreak days',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primaryContainer,
                border: Border.all(
                  color: colors.primary,
                  width: 4,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                '$currentStreak',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$currentStreak day streak',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Best streak: $bestStreak ${bestStreak == 1 ? 'day' : 'days'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
