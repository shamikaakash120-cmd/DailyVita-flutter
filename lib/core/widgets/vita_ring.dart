import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Signature DailyVita circular wellness progress ring rendered with [CustomPainter].
class VitaRing extends StatefulWidget {
  const VitaRing({
    super.key,
    required this.value,
    this.size = 120,
    this.strokeWidth = 12,
    this.label,
    this.progressColor,
    this.trackColor,
  });

  /// Wellness score between 0 and 100.
  final num value;
  final double size;
  final double strokeWidth;
  final String? label;
  final Color? progressColor;
  final Color? trackColor;

  @override
  State<VitaRing> createState() => _VitaRingState();
}

class _VitaRingState extends State<VitaRing> {
  double _previousValue = 0;

  double get _clampedTarget => widget.value.toDouble().clamp(0.0, 100.0);

  @override
  void didUpdateWidget(covariant VitaRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previousValue = oldWidget.value.toDouble().clamp(0.0, 100.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final effectiveTrackColor = widget.trackColor ?? colors.primaryContainer;
    final effectiveProgressColor = widget.progressColor ?? colors.primary;
    final target = _clampedTarget;
    final targetInt = target.round();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      container: true,
      label: 'Wellness score $targetInt of 100',
      child: ExcludeSemantics(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: reduceMotion ? target : _previousValue,
              end: target,
            ),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) {
              return CustomPaint(
                painter: _VitaRingPainter(
                  progress: (animatedValue / 100.0).clamp(0.0, 1.0),
                  strokeWidth: widget.strokeWidth,
                  trackColor: effectiveTrackColor,
                  progressColor: effectiveProgressColor,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${animatedValue.round()}',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                          fontSize: widget.size * 0.24,
                        ),
                      ),
                      if (widget.label != null)
                        Text(
                          widget.label!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VitaRingPainter extends CustomPainter {
  const _VitaRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * progress;

    canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _VitaRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
