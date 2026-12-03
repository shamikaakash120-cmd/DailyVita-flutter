/// Pure-Dart badge definitions, unlock evaluation, and new-unlock detection.
class BadgeIds {
  const BadgeIds._();

  static const String firstWorkout = 'first_workout';
  static const String sevenDayStreak = 'seven_day_streak';
  static const String hydrationHero = 'hydration_hero';
  static const String moodTracker = 'mood_tracker';
  static const String mealLogger = 'meal_logger';
  static const String earlyProgress = 'early_progress';
  static const String first5k = 'first_5k';
  static const String flexible = 'flexible';
}

/// Aggregated user statistics evaluated against badge unlock rules.
class BadgeStats {
  const BadgeStats({
    required this.workoutCount,
    required this.bestStreak,
    required this.waterGoalDays,
    required this.moodEntryCount,
    required this.mealLoggedDays,
    required this.maxScore,
    this.maxDistanceKm = 0.0,
    this.timedTenMinCount = 0,
  });

  const BadgeStats.empty()
      : workoutCount = 0,
        bestStreak = 0,
        waterGoalDays = 0,
        moodEntryCount = 0,
        mealLoggedDays = 0,
        maxScore = 0,
        maxDistanceKm = 0.0,
        timedTenMinCount = 0;

  final int workoutCount;
  final int bestStreak;
  final int waterGoalDays;
  final int moodEntryCount;
  final int mealLoggedDays;
  final int maxScore;
  final double maxDistanceKm;
  final int timedTenMinCount;
}

/// Evaluated state for a single achievement badge.
class BadgeProgress {
  const BadgeProgress({
    required this.id,
    required this.title,
    required this.description,
    required this.unitLabel,
    required this.current,
    required this.target,
    required this.isUnlocked,
    this.unlockedAt,
  });

  final String id;
  final String title;
  final String description;
  final String unitLabel;
  final int current;
  final int target;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  String get progressLabel {
    final clamped = current < 0 ? 0 : (current > target ? target : current);
    return '$clamped of $target $unitLabel';
  }
}

/// Evaluates DailyVita achievement badges from aggregated user stats.
class BadgeService {
  const BadgeService();

  List<BadgeProgress> evaluate(
    BadgeStats stats, {
    Map<String, DateTime> unlockedDates = const <String, DateTime>{},
  }) {
    return <BadgeProgress>[
      _build(
        id: BadgeIds.firstWorkout,
        title: 'First workout',
        description: 'Log at least 1 workout.',
        unitLabel: 'workouts',
        current: stats.workoutCount,
        target: 1,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.sevenDayStreak,
        title: '7-day streak',
        description: 'Reach a best wellness streak of 7 days.',
        unitLabel: 'days',
        current: stats.bestStreak,
        target: 7,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.hydrationHero,
        title: 'Hydration hero',
        description: 'Reach your daily water goal on 7 different days.',
        unitLabel: 'days',
        current: stats.waterGoalDays,
        target: 7,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.moodTracker,
        title: 'Mood tracker',
        description: 'Log at least 5 mood journal entries.',
        unitLabel: 'entries',
        current: stats.moodEntryCount,
        target: 5,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.mealLogger,
        title: 'Meal logger',
        description: 'Log meals on 7 different days.',
        unitLabel: 'days',
        current: stats.mealLoggedDays,
        target: 7,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.earlyProgress,
        title: 'Early progress',
        description: 'Achieve a daily Wellness Score of 80 or more.',
        unitLabel: 'score',
        current: stats.maxScore,
        target: 80,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.first5k,
        title: 'First 5K',
        description: 'Complete a single distance exercise of at least 5 km.',
        unitLabel: 'km',
        current: stats.maxDistanceKm.floor(),
        target: 5,
        unlockedDates: unlockedDates,
      ),
      _build(
        id: BadgeIds.flexible,
        title: 'Flexible',
        description: 'Log 5 timed workouts or mobility exercises of 10+ min.',
        unitLabel: 'sessions',
        current: stats.timedTenMinCount,
        target: 5,
        unlockedDates: unlockedDates,
      ),
    ];
  }

  /// Returns badges that are currently unlocked and not yet in [previouslyUnlockedIds].
  List<BadgeProgress> detectNewUnlocks(
    List<BadgeProgress> evaluated,
    Set<String> previouslyUnlockedIds,
  ) {
    return evaluated
        .where((b) => b.isUnlocked && !previouslyUnlockedIds.contains(b.id))
        .toList();
  }

  BadgeProgress _build({
    required String id,
    required String title,
    required String description,
    required String unitLabel,
    required int current,
    required int target,
    required Map<String, DateTime> unlockedDates,
  }) {
    final safeCurrent = current < 0 ? 0 : current;
    final unlocked = safeCurrent >= target;
    return BadgeProgress(
      id: id,
      title: title,
      description: description,
      unitLabel: unitLabel,
      current: safeCurrent,
      target: target,
      isUnlocked: unlocked,
      unlockedAt: unlocked ? unlockedDates[id] : null,
    );
  }
}
