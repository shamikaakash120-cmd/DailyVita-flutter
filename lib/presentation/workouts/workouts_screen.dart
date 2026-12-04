import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../data/local/tables.dart';
import '../../providers/app_providers.dart';
import 'workout_list_view_model.dart';

/// Train tab displaying searchable, filterable offline-first workouts.
class WorkoutsScreen extends ConsumerStatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  ConsumerState<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends ConsumerState<WorkoutsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onDelete(WorkoutListItem item) async {
    final actions = ref.read(workoutListActionsProvider);
    final result = await actions.deleteWorkout(item.workout.id);
    if (!mounted) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted "${item.workout.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  actions.restoreWorkout(item.workout.id);
                },
              ),
            ),
          );
      },
      failure: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(workoutListFilterProvider.notifier).clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final filter = ref.watch(workoutListFilterProvider);
    final workoutsAsync = ref.watch(workoutListProvider);

    return Scaffold(
      appBar: const DailyVitaAppBar(title: 'Workouts'),
      floatingActionButton: Semantics(
        button: true,
        label: 'New workout',
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/workouts/new'),
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          icon: const Icon(Icons.add),
          label: const Text('New workout'),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.pagePadding,
              12,
              AppConstants.pagePadding,
              8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  textField: true,
                  label: 'Search workouts',
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => ref
                        .read(workoutListFilterProvider.notifier)
                        .setSearchQuery(value),
                    decoration: InputDecoration(
                      hintText: 'Search workouts',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: filter.searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchController.clear();
                                ref
                                    .read(workoutListFilterProvider.notifier)
                                    .setSearchQueryImmediate('');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      VitaChip(
                        label: 'All',
                        selected: filter.selectedType == null,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(null),
                      ),
                      const SizedBox(width: 8),
                      VitaChip(
                        label: 'Strength',
                        selected: filter.selectedType == WorkoutType.strength,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(WorkoutType.strength),
                      ),
                      const SizedBox(width: 8),
                      VitaChip(
                        label: 'Cardio',
                        selected: filter.selectedType == WorkoutType.cardio,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(WorkoutType.cardio),
                      ),
                      const SizedBox(width: 8),
                      VitaChip(
                        label: 'Bodyweight',
                        selected: filter.selectedType == WorkoutType.bodyweight,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(WorkoutType.bodyweight),
                      ),
                      const SizedBox(width: 8),
                      VitaChip(
                        label: 'Yoga and Mobility',
                        selected:
                            filter.selectedType == WorkoutType.yogaAndMobility,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(WorkoutType.yogaAndMobility),
                      ),
                      const SizedBox(width: 8),
                      VitaChip(
                        label: 'Recovery',
                        selected: filter.selectedType == WorkoutType.recovery,
                        onSelected: (_) => ref
                            .read(workoutListFilterProvider.notifier)
                            .setType(WorkoutType.recovery),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: workoutsAsync.when(
              loading: () => const VitaLoader(message: 'Loading workouts...'),
              error: (error, _) => VitaErrorView(
                message: error.toString(),
                onRetry: () => ref.invalidate(workoutListProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  if (filter.hasActiveFilter) {
                    return VitaEmptyState(
                      icon: Icons.search_off_outlined,
                      title: 'No matching workouts',
                      message:
                          'Try a different workout or exercise name, or clear filters.',
                      actionLabel: 'Clear filters',
                      onAction: _clearFilters,
                    );
                  }
                  return VitaEmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: 'No workouts yet',
                    message:
                        'Log your strength, cardio, or home sessions offline.',
                    actionLabel: 'Create your first workout',
                    onAction: () => context.push('/workouts/new'),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.pagePadding,
                    4,
                    AppConstants.pagePadding,
                    96,
                  ),
                  itemCount: items.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (index == items.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Swipe a card to delete',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    final item = items[index];
                    return Dismissible(
                      key: ValueKey(item.workout.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: colors.error,
                          borderRadius:
                              BorderRadius.circular(AppConstants.cardRadius),
                        ),
                        child: Icon(
                          Icons.delete_outline,
                          color: colors.onError,
                        ),
                      ),
                      onDismissed: (_) => _onDelete(item),
                      child: VitaCard(
                        onTap: () =>
                            context.push('/workouts/${item.workout.id}/edit'),
                        semanticLabel:
                            '${item.workout.name}, ${item.summaryLineFor(ref.watch(unitsProvider).distanceUnit)}, ${item.relativeDate()}',
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.workout.name,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.summaryLineFor(
                                      ref.watch(unitsProvider).distanceUnit,
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  item.relativeDate(),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Start workout',
                                  constraints: const BoxConstraints(
                                    minWidth: AppConstants.minTouchTarget,
                                    minHeight: AppConstants.minTouchTarget,
                                  ),
                                  onPressed: () => context.push(
                                    '/workouts/${item.workout.id}/session',
                                  ),
                                  icon: Icon(
                                    Icons.play_arrow_outlined,
                                    color: colors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
