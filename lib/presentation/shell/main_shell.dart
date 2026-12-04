import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/offline_banner.dart';

/// Persistent 5-tab bottom navigation shell for DailyVita's core sections.
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(BuildContext context, int index) {
    final isReselect = index == navigationShell.currentIndex;
    if (isReselect) {
      final controller = PrimaryScrollController.maybeOf(context);
      if (controller != null && controller.hasClients) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }
    navigationShell.goBranch(
      index,
      initialLocation: isReselect,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final currentIndex = navigationShell.currentIndex;

    return PopScope(
      canPop: currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: Column(
          children: [
            const OfflineBanner(),
            Expanded(child: navigationShell),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.outline, width: 1),
            ),
          ),
          child: NavigationBar(
            height: 72,
            selectedIndex: currentIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            indicatorColor: colors.primaryContainer,
            onDestinationSelected: (index) =>
                _onDestinationSelected(context, index),
            destinations: [
              NavigationDestination(
                icon: Semantics(
                  label: 'Home tab',
                  child: const Icon(Icons.home_outlined),
                ),
                selectedIcon: Semantics(
                  label: 'Home tab selected',
                  child: Icon(Icons.home, color: colors.primary),
                ),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Semantics(
                  label: 'Train tab',
                  child: const Icon(Icons.fitness_center_outlined),
                ),
                selectedIcon: Semantics(
                  label: 'Train tab selected',
                  child: Icon(Icons.fitness_center, color: colors.primary),
                ),
                label: 'Train',
              ),
              NavigationDestination(
                icon: Semantics(
                  label: 'Food tab',
                  child: const Icon(Icons.restaurant_outlined),
                ),
                selectedIcon: Semantics(
                  label: 'Food tab selected',
                  child: Icon(Icons.restaurant, color: colors.primary),
                ),
                label: 'Food',
              ),
              NavigationDestination(
                icon: Semantics(
                  label: 'Habits tab',
                  child: const Icon(Icons.water_drop_outlined),
                ),
                selectedIcon: Semantics(
                  label: 'Habits tab selected',
                  child: Icon(Icons.water_drop, color: colors.primary),
                ),
                label: 'Habits',
              ),
              NavigationDestination(
                icon: Semantics(
                  label: 'Progress tab',
                  child: const Icon(Icons.insights_outlined),
                ),
                selectedIcon: Semantics(
                  label: 'Progress tab selected',
                  child: Icon(Icons.insights, color: colors.primary),
                ),
                label: 'Progress',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
