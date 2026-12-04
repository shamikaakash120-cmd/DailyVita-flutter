import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows a brief (< 1.5s) ring-burst + confetti celebration overlay unless
/// reduced motion (`disableAnimations`) is enabled, and triggers a haptic.
class CelebrationOverlay {
  const CelebrationOverlay._();

  static void show(
    BuildContext context, {
    Duration duration = const Duration(milliseconds: 1200),
  }) {
    HapticFeedback.mediumImpact();
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return;
    }

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CelebrationBurstLayer(
        key: const Key('celebration_burst_layer'),
        duration: duration,
        onComplete: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _CelebrationBurstLayer extends StatefulWidget {
  const _CelebrationBurstLayer({
    super.key,
    required this.duration,
    required this.onComplete,
  });

  final Duration duration;
  final VoidCallback onComplete;

  @override
  State<_CelebrationBurstLayer> createState() => _CelebrationBurstLayerState();
}

class _CelebrationBurstLayerState extends State<_CelebrationBurstLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: MediaQuery.sizeOf(context),
            painter: _RingBurstPainter(
              progress: _controller.value,
              palette: [
                colors.primary,
                colors.secondary,
                colors.tertiary,
                colors.primaryContainer,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RingBurstPainter extends CustomPainter {
  const _RingBurstPainter({
    required this.progress,
    required this.palette,
  });

  final double progress;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.28);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    final eased = Curves.easeOutCubic.transform(progress);

    // Expanding ring burst
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0 * (1.0 - progress * 0.5)
      ..color = palette.first.withValues(alpha: opacity * 0.75);
    canvas.drawCircle(center, 24 + eased * 110, ringPaint);

    // Lightweight confetti particles
    const particleCount = 18;
    for (var i = 0; i < particleCount; i++) {
      final angle = (i / particleCount) * math.pi * 2;
      final radius = 18 + eased * (90 + (i % 3) * 28);
      final dx = center.dx + math.cos(angle) * radius;
      final dy = center.dy + math.sin(angle) * radius + (eased * 24);
      final paint = Paint()
        ..color = palette[i % palette.length].withValues(alpha: opacity);
      canvas.drawCircle(Offset(dx, dy), 4.0 - (progress * 1.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingBurstPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
