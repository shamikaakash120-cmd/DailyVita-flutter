import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/vita_button.dart';
import '../../../core/widgets/vita_card.dart';
import '../../../domain/services/badge_service.dart';

IconData _iconForBadge(String id) {
  return switch (id) {
    BadgeIds.firstWorkout => Icons.fitness_center,
    BadgeIds.sevenDayStreak => Icons.local_fire_department_outlined,
    BadgeIds.hydrationHero => Icons.water_drop_outlined,
    BadgeIds.moodTracker => Icons.mood_outlined,
    BadgeIds.mealLogger => Icons.restaurant_outlined,
    BadgeIds.earlyProgress => Icons.workspace_premium_outlined,
    BadgeIds.first5k => Icons.directions_run,
    BadgeIds.flexible => Icons.self_improvement,
    _ => Icons.emoji_events_outlined,
  };
}

/// Celebratory modal shown once when a user unlocks a new badge.
Future<void> showBadgeUnlockDialog(
  BuildContext context,
  BadgeProgress badge,
) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primaryContainer,
              border: Border.all(color: colors.primary, width: 2.5),
            ),
            child: Icon(
              _iconForBadge(badge.id),
              size: 34,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            badge.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Great job!',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            badge.description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: [
        VitaButton(
          label: 'Close',
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}

/// Grid card displaying locked and unlocked achievement badges.
class BadgesCard extends StatelessWidget {
  const BadgesCard({
    super.key,
    required this.badges,
  });

  final List<BadgeProgress> badges;

  void _openBadgeSheet(BuildContext context, BadgeProgress badge) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BadgeRing(badge: badge, size: 64),
              const SizedBox(height: 12),
              Text(
                badge.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                badge.description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                badge.isUnlocked ? 'Unlocked' : badge.progressLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: badge.isUnlocked
                      ? colors.primary
                      : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return VitaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Badges',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 300 ? 2 : 3;
              const spacing = 12.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: 14,
                children: badges.map((badge) {
                  return SizedBox(
                    width: itemWidth,
                    child: Semantics(
                      button: true,
                      excludeSemantics: true,
                      label:
                          '${badge.title}, ${badge.isUnlocked ? 'unlocked' : 'locked'}, ${badge.progressLabel}',
                      child: InkWell(
                        onTap: () => _openBadgeSheet(context, badge),
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppConstants.minTouchTarget,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 2,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _BadgeRing(badge: badge, size: 52),
                                const SizedBox(height: 6),
                                Text(
                                  badge.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  badge.isUnlocked
                                      ? 'Unlocked'
                                      : badge.progressLabel,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BadgeRing extends StatelessWidget {
  const _BadgeRing({required this.badge, required this.size});

  final BadgeProgress badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (badge.isUnlocked) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.primaryContainer,
          border: Border.all(color: colors.primary, width: 2),
        ),
        child: Icon(
          _iconForBadge(badge.id),
          color: colors.primary,
          size: size * 0.46,
        ),
      );
    }

    return CustomPaint(
      painter: _DashedCirclePainter(color: colors.outline),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          Icons.lock_outline,
          color: colors.onSurfaceVariant,
          size: size * 0.42,
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final radius = math.min(size.width, size.height) / 2 - 1;
    final center = Offset(size.width / 2, size.height / 2);
    const dashCount = 12;
    const sweep = (2 * math.pi) / dashCount;

    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweep,
        sweep * 0.55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}
