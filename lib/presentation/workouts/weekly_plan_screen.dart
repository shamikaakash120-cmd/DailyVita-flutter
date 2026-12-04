import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../data/local/app_database.dart';
import '../../domain/weekly_plan_resolver.dart';
import '../../providers/app_providers.dart';

/// Streams the signed-in user's reusable workout routines (`isRoutine = true`).
final routinesStreamProvider = StreamProvider<List<Workout>>(
  retry: (_, _) => null,
  (ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return Stream<List<Workout>>.value(const []);
    return ref.watch(routineRepositoryProvider).watchRoutines(userId);
  },
);

/// Streams the signed-in user's Monday–Sunday weekly training plan.
final weeklyPlanStreamProvider = StreamProvider<List<WeeklyPlan>>(
  retry: (_, _) => null,
  (ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return Stream<List<WeeklyPlan>>.value(const []);
    return ref.watch(planRepositoryProvider).watchPlan(userId);
  },
);

/// Weekly training plan screen (`/workouts/plan`) showing Monday–Sunday.
class WeeklyPlanScreen extends ConsumerWidget {
  const WeeklyPlanScreen({super.key});

  Future<void> _openDaySheet(
    BuildContext context,
    WidgetRef ref, {
    required int dayOfWeek,
    required List<Workout> routines,
    required WeeklyPlan? currentPlan,
  }) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final planRepo = ref.read(planRepositoryProvider);
    final dayName = WeeklyPlanResolver.weekdayLabel(dayOfWeek);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.pagePadding,
              16,
              AppConstants.pagePadding,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  dayName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (routines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'No routines yet. Save any workout as a routine to assign it here.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: routines.length,
                      itemBuilder: (context, index) {
                        final routine = routines[index];
                        final selected = currentPlan?.routineId == routine.id;
                        return ListTile(
                          leading: Icon(
                            selected
                                ? Icons.check_circle
                                : Icons.fitness_center_outlined,
                            color: selected ? colors.primary : null,
                          ),
                          title: Text(routine.name),
                          subtitle: Text('${routine.durationMin} min'),
                          onTap: () async {
                            await planRepo.assignRoutine(
                              userId: userId,
                              dayOfWeek: dayOfWeek,
                              routineId: routine.id,
                            );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                        );
                      },
                    ),
                  ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.self_improvement_outlined,
                    color: colors.primary,
                  ),
                  title: const Text('Rest day'),
                  onTap: () async {
                    await planRepo.markRestDay(
                      userId: userId,
                      dayOfWeek: dayOfWeek,
                    );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                  },
                ),
                if (currentPlan != null)
                  ListTile(
                    leading: Icon(Icons.clear_outlined, color: colors.error),
                    title: Text(
                      'Clear day',
                      style: TextStyle(color: colors.error),
                    ),
                    onTap: () async {
                      await planRepo.clearDay(
                        userId: userId,
                        dayOfWeek: dayOfWeek,
                      );
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final planAsync = ref.watch(weeklyPlanStreamProvider);
    final routinesAsync = ref.watch(routinesStreamProvider);
    final todayWeekday = DateTime.now().weekday;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly plan'),
      ),
      body: SafeArea(
        child: planAsync.when(
          loading: () => const VitaLoader(message: 'Loading weekly plan...'),
          error: (err, _) => VitaErrorView(
            message: err.toString(),
            onRetry: () => ref.invalidate(weeklyPlanStreamProvider),
          ),
          data: (plans) {
            final routines = routinesAsync.value ?? const <Workout>[];
            final routinesById = {for (final r in routines) r.id: r};
            final planByDay = {for (final p in plans) p.dayOfWeek: p};
            final plannedCount = WeeklyPlanResolver.plannedWorkoutCount(plans);

            return ListView(
              padding: const EdgeInsets.all(AppConstants.pagePadding),
              children: [
                VitaCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '$plannedCount planned workout${plannedCount == 1 ? '' : 's'} this week',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (var day = 1; day <= 7; day++) ...[
                  _WeekdayPlanCard(
                    dayOfWeek: day,
                    isToday: day == todayWeekday,
                    plan: planByDay[day],
                    routine: planByDay[day]?.routineId != null
                        ? routinesById[planByDay[day]!.routineId!]
                        : null,
                    onTap: () => _openDaySheet(
                      context,
                      ref,
                      dayOfWeek: day,
                      routines: routines,
                      currentPlan: planByDay[day],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WeekdayPlanCard extends StatelessWidget {
  const _WeekdayPlanCard({
    required this.dayOfWeek,
    required this.isToday,
    required this.plan,
    required this.routine,
    required this.onTap,
  });

  final int dayOfWeek;
  final bool isToday;
  final WeeklyPlan? plan;
  final Workout? routine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dayLabel = WeeklyPlanResolver.weekdayLabel(dayOfWeek);

    final String statusText;
    if (plan == null) {
      statusText = 'Not planned';
    } else if (plan!.routineId == null) {
      statusText = 'Rest day';
    } else {
      statusText = routine?.name ?? 'Planned workout';
    }

    return VitaCard(
      onTap: onTap,
      semanticLabel: '$dayLabel${isToday ? ', today' : ''}, $statusText',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      dayLabel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isToday ? colors.primary : null,
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Today',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  statusText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: plan == null
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.edit_outlined,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
