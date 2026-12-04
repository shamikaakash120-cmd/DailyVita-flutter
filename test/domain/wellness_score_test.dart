import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = WellnessScoreService();

  group('WellnessScoreService.calculateBreakdown', () {
    test('all-zero input gives 0', () {
      const input = DailyWellnessInput(
        caloriesConsumed: 0,
        calorieGoal: 2000,
        waterGlasses: 0,
        waterGoal: 8,
        workoutDone: false,
        sleepHours: 0,
        sleepGoal: 8,
        moodLogged: false,
      );

      final result = service.calculateBreakdown(input);
      expect(result.total, 0);
      expect(result.caloriesScore, 0);
      expect(result.waterScore, 0);
      expect(result.workoutScore, 0);
      expect(result.sleepScore, 0);
      expect(result.moodScore, 0);
    });

    test('perfect day gives 100', () {
      const input = DailyWellnessInput(
        caloriesConsumed: 2000,
        calorieGoal: 2000,
        waterGlasses: 8,
        waterGoal: 8,
        workoutDone: true,
        sleepHours: 8,
        sleepGoal: 8,
        moodLogged: true,
      );

      final result = service.calculateBreakdown(input);
      expect(result.total, 100);
      expect(result.caloriesScore, 100);
      expect(result.waterScore, 100);
      expect(result.workoutScore, 100);
      expect(result.sleepScore, 100);
      expect(result.moodScore, 100);
    });

    test('calories at +/-10% of goal give full calories score', () {
      const minus10 = DailyWellnessInput(
        caloriesConsumed: 1800,
        calorieGoal: 2000,
        waterGlasses: 0,
        waterGoal: 8,
        workoutDone: false,
        sleepHours: 0,
        sleepGoal: 8,
        moodLogged: false,
      );
      const plus10 = DailyWellnessInput(
        caloriesConsumed: 2200,
        calorieGoal: 2000,
        waterGlasses: 0,
        waterGoal: 8,
        workoutDone: false,
        sleepHours: 0,
        sleepGoal: 8,
        moodLogged: false,
      );

      expect(service.calculateBreakdown(minus10).caloriesScore, 100);
      expect(service.calculateBreakdown(plus10).caloriesScore, 100);
    });

    test('calories at double the goal reduce the score', () {
      const doubleGoal = DailyWellnessInput(
        caloriesConsumed: 4000,
        calorieGoal: 2000,
        waterGlasses: 8,
        waterGoal: 8,
        workoutDone: true,
        sleepHours: 8,
        sleepGoal: 8,
        moodLogged: true,
      );

      final result = service.calculateBreakdown(doubleGoal);
      expect(result.caloriesScore, lessThan(100));
      expect(result.total, lessThan(100));
    });

    test('goals of 0 and negative values do not crash', () {
      const zeroGoals = DailyWellnessInput(
        caloriesConsumed: -100,
        calorieGoal: 0,
        waterGlasses: -2,
        waterGoal: 0,
        workoutDone: false,
        sleepHours: -3,
        sleepGoal: 0,
        moodLogged: false,
      );

      final result = service.calculateBreakdown(zeroGoals);
      expect(result.total, 0);
      expect(result.caloriesScore, 0);
      expect(result.waterScore, 0);
      expect(result.sleepScore, 0);
    });

    test('component weights add up to 25 + 20 + 25 + 15 + 15 = 100', () {
      int soloScore({
        bool calories = false,
        bool water = false,
        bool workout = false,
        bool sleep = false,
        bool mood = false,
      }) {
        return service
            .calculateBreakdown(
              DailyWellnessInput(
                caloriesConsumed: calories ? 2000 : 0,
                calorieGoal: 2000,
                waterGlasses: water ? 8 : 0,
                waterGoal: 8,
                workoutDone: workout,
                sleepHours: sleep ? 8 : 0,
                sleepGoal: 8,
                moodLogged: mood,
              ),
            )
            .total;
      }

      expect(soloScore(calories: true), 25);
      expect(soloScore(water: true), 20);
      expect(soloScore(workout: true), 25);
      expect(soloScore(sleep: true), 15);
      expect(soloScore(mood: true), 15);
    });

    test('labelForScore returns expected tier labels', () {
      expect(service.labelForScore(0), 'Getting started');
      expect(service.labelForScore(39), 'Getting started');
      expect(service.labelForScore(40), 'Keep going');
      expect(service.labelForScore(59), 'Keep going');
      expect(service.labelForScore(60), 'Good');
      expect(service.labelForScore(79), 'Good');
      expect(service.labelForScore(80), 'Excellent');
      expect(service.labelForScore(100), 'Excellent');
    });
  });

  group('WellnessScoreService.calculateStreak', () {
    final today = DateTime(2026, 12, 2);

    test('empty list returns zero current and best streak', () {
      final result = service.calculateStreak(const [], now: today);
      expect(result.currentStreak, 0);
      expect(result.bestStreak, 0);
    });

    test('broken streak resets current streak while preserving best streak', () {
      final result = service.calculateStreak(
        [
          DailyWellnessScore(date: today.subtract(const Duration(days: 6)), score: 80),
          DailyWellnessScore(date: today.subtract(const Duration(days: 5)), score: 75),
          DailyWellnessScore(date: today.subtract(const Duration(days: 4)), score: 70),
          // Day -3 missed (score < 60), breaking the streak.
          DailyWellnessScore(date: today.subtract(const Duration(days: 3)), score: 45),
          DailyWellnessScore(date: today, score: 85),
        ],
        now: today,
      );

      expect(result.currentStreak, 1);
      expect(result.bestStreak, 3);
    });

    test('streak ending yesterday still counts as active current streak', () {
      final result = service.calculateStreak(
        [
          DailyWellnessScore(date: today.subtract(const Duration(days: 3)), score: 65),
          DailyWellnessScore(date: today.subtract(const Duration(days: 2)), score: 70),
          DailyWellnessScore(date: today.subtract(const Duration(days: 1)), score: 90),
        ],
        now: today,
      );

      expect(result.currentStreak, 3);
      expect(result.bestStreak, 3);
    });
  });
}
