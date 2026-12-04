import 'package:flutter/material.dart';

/// Mini 7-bar sparkline for weekly Wellness Scores using [CustomPainter].
class WeeklySparkline extends StatelessWidget {
  const WeeklySparkline({
    super.key,
    required this.scores,
    this.height = 36,
    this.width = 96,
  });

  final List<int> scores;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _WeeklySparklinePainter(
          scores: scores,
          activeColor: colors.primary,
          emptyColor: colors.surfaceContainerHighest,
        ),
      ),
    );
  }
}

class _WeeklySparklinePainter extends CustomPainter {
  const _WeeklySparklinePainter({
    required this.scores,
    required this.activeColor,
    required this.emptyColor,
  });

  final List<int> scores;
  final Color activeColor;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.isEmpty) return;
    final count = scores.length;
    const gap = 4.0;
    final barWidth = ((size.width - gap * (count - 1)) / count).clamp(4.0, 16.0);

    for (var i = 0; i < count; i++) {
      final score = scores[i].clamp(0, 100);
      final fraction = score / 100.0;
      final barHeight = score == 0 ? 4.0 : (size.height * fraction).clamp(6.0, size.height);
      final left = i * (barWidth + gap);
      final top = size.height - barHeight;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        const Radius.circular(3),
      );
      final paint = Paint()
        ..color = score == 0
            ? emptyColor
            : (i == count - 1 ? activeColor : activeColor.withValues(alpha: 0.7));
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklySparklinePainter oldDelegate) {
    return oldDelegate.scores != scores ||
        oldDelegate.activeColor != activeColor;
  }
}
