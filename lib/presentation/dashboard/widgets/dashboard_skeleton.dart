import 'package:flutter/material.dart';

import '../../../core/widgets/vita_card.dart';

/// Animated skeleton placeholders displayed while [dashboardStateProvider] loads.
class DashboardSkeleton extends StatefulWidget {
  const DashboardSkeleton({super.key});

  @override
  State<DashboardSkeleton> createState() => _DashboardSkeletonState();
}

class _DashboardSkeletonState extends State<DashboardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Loading dashboard',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final opacity = 0.45 + (_controller.value * 0.40);
          final fill = colors.primaryContainer.withValues(alpha: opacity);

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              VitaCard(
                child: Row(
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: fill,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SkeletonBar(width: 72, height: 12, color: fill),
                          const SizedBox(height: 8),
                          _SkeletonBar(width: 140, height: 20, color: fill),
                          const SizedBox(height: 8),
                          _SkeletonBar(width: 96, height: 14, color: fill),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VitaCard(
                      child: _SkeletonBar(
                        width: double.infinity,
                        height: 88,
                        color: fill,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VitaCard(
                      child: _SkeletonBar(
                        width: double.infinity,
                        height: 88,
                        color: fill,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: VitaCard(
                      child: _SkeletonBar(
                        width: double.infinity,
                        height: 76,
                        color: fill,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VitaCard(
                      child: _SkeletonBar(
                        width: double.infinity,
                        height: 76,
                        color: fill,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VitaCard(
                child: _SkeletonBar(
                  width: double.infinity,
                  height: 96,
                  color: fill,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}
