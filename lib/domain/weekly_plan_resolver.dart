import '../core/utils/date_utils.dart';
import '../data/local/app_database.dart';

/// Resolution outcome for today's scheduled workout plan.
enum TodayPlanKind {
  plannedRoutine,
  restDay,
  noPlan,
}

/// Resolved plan status for the Dashboard "Today's workout" card.
class TodayPlanResolution {
  const TodayPlanResolution({
    required this.kind,
    this.routine,
    this.yesterdayMissedRoutine,
  });

  final TodayPlanKind kind;
  final Workout? routine;
  final Workout? yesterdayMissedRoutine;
}

/// Pure-Dart resolver mapping weekday numbers (1=Mon..7=Sun) to routines,
/// rest days, and missed-workout nudges.
abstract final class WeeklyPlanResolver {
  static const List<String> weekdayNames = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String weekdayLabel(int dayOfWeek) {
    if (dayOfWeek < 1 || dayOfWeek > 7) return 'Day $dayOfWeek';
    return weekdayNames[dayOfWeek - 1];
  }

  /// Counts how many days in [plans] have a routine assigned (non-null routineId).
  static int plannedWorkoutCount(List<WeeklyPlan> plans) {
    return plans
        .where((p) => !p.isDeleted && p.routineId != null)
        .map((p) => p.dayOfWeek)
        .toSet()
        .length;
  }

  /// Resolves today's plan and whether yesterday's planned routine was missed.
  static TodayPlanResolution resolveForDate({
    required DateTime now,
    required List<WeeklyPlan> plans,
    required List<Workout> routines,
    required List<Workout> loggedWorkouts,
  }) {
    final activeRoutines = <String, Workout>{
      for (final r in routines)
        if (!r.isDeleted && r.isRoutine) r.id: r,
    };

    WeeklyPlan? findPlanForWeekday(int weekday) {
      for (final p in plans) {
        if (!p.isDeleted && p.dayOfWeek == weekday) return p;
      }
      return null;
    }

    final todayPlan = findPlanForWeekday(now.weekday);
    TodayPlanKind kind;
    Workout? todayRoutine;

    if (todayPlan == null) {
      kind = TodayPlanKind.noPlan;
    } else if (todayPlan.routineId == null) {
      kind = TodayPlanKind.restDay;
    } else {
      final matched = activeRoutines[todayPlan.routineId!];
      if (matched != null) {
        kind = TodayPlanKind.plannedRoutine;
        todayRoutine = matched;
      } else {
        kind = TodayPlanKind.noPlan;
      }
    }

    // Check yesterday's plan for a gentle "Pick up where you left off" nudge.
    final yesterday = now.subtract(const Duration(days: 1));
    final yesterdayPlan = findPlanForWeekday(yesterday.weekday);
    Workout? missedRoutine;
    if (yesterdayPlan != null && yesterdayPlan.routineId != null) {
      final yRoutine = activeRoutines[yesterdayPlan.routineId!];
      if (yRoutine != null) {
        final completedYesterday = loggedWorkouts.any(
          (w) =>
              !w.isDeleted &&
              !w.isRoutine &&
              AppDateUtils.isSameDay(w.performedAt, yesterday),
        );
        if (!completedYesterday) {
          missedRoutine = yRoutine;
        }
      }
    }

    return TodayPlanResolution(
      kind: kind,
      routine: todayRoutine,
      yesterdayMissedRoutine: missedRoutine,
    );
  }
}
