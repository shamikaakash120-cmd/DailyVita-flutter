import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/workout_templates.dart';
import '../../core/widgets/daily_vita_app_bar.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../providers/app_providers.dart';
import 'weekly_plan_screen.dart';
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

  Future<void> _renameRoutine(Workout routine) async {
    final controller = TextEditingController(text: routine.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename routine'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Routine name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || !mounted) return;
    await ref.read(routineRepositoryProvider).renameRoutine(routine, newName);
  }

  Future<void> _deleteRoutine(Workout routine) async {
    final repo = ref.read(routineRepositoryProvider);
    final res = await repo.deleteRoutine(routine.userId, routine.id);
    if (!mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted routine "${routine.name}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repo.restoreRoutine(routine.id),
              ),
            ),
          );
      },
      failure: (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err.message)),
      ),
    );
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
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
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
                                          .read(
                                            workoutListFilterProvider.notifier,
                                          )
                                          .setSearchQueryImmediate('');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/workouts/plan'),
                      icon: const Icon(
                        Icons.calendar_view_week_outlined,
                        size: 18,
                      ),
                      label: const Text('Plan'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          AppConstants.minTouchTarget,
                          AppConstants.minTouchTarget,
                        ),
                      ),
                    ),
                  ],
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
                if ((ref.watch(routinesStreamProvider).value ?? const [])
                    .isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'My routines',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount:
                          ref.watch(routinesStreamProvider).value!.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, idx) {
                        final routine =
                            ref.watch(routinesStreamProvider).value![idx];
                        return SizedBox(
                          width: 220,
                          child: VitaCard(
                            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () async {
                                      final repo = ref
                                          .read(routineRepositoryProvider);
                                      final ex = await repo.getExercises(
                                        routine.userId,
                                        routine.id,
                                      );
                                      final res =
                                          await repo.startWorkoutFromRoutine(
                                        routine,
                                        ex,
                                      );
                                      if (!context.mounted) return;
                                      res.when(
                                        success: (id) => context.push(
                                          '/workouts/$id/session',
                                        ),
                                        failure: (_) {},
                                      );
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          routine.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${routine.durationMin} min • Tap to start',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Routine actions',
                                  onSelected: (action) async {
                                    final repo =
                                        ref.read(routineRepositoryProvider);
                                    if (action == 'rename') {
                                      await _renameRoutine(routine);
                                    } else if (action == 'duplicate') {
                                      final ex = await repo.getExercises(
                                        routine.userId,
                                        routine.id,
                                      );
                                      await repo.duplicateRoutine(routine, ex);
                                    } else if (action == 'delete') {
                                      await _deleteRoutine(routine);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Rename'),
                                    ),
                                    PopupMenuItem(
                                      value: 'duplicate',
                                      child: Text('Duplicate'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: WorkoutTemplates.all.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final tpl = WorkoutTemplates.all[idx];
                        return ActionChip(
                          label: Text(tpl.title),
                          onPressed: () async {
                            final uid = ref.read(currentUserIdProvider);
                            if (uid == null) return;
                            final res = await ref
                                .read(routineRepositoryProvider)
                                .startWorkoutFromTemplate(uid, tpl);
                            if (!context.mounted) return;
                            res.when(
                              success: (id) =>
                                  context.push('/workouts/$id/session'),
                              failure: (_) {},
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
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
