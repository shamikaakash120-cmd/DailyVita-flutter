import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/services/celebration_service.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/domain/weekly_plan_resolver.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_screen.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/widgets/celebration_overlay.dart';
import 'package:daily_vita/presentation/widgets/weekly_sparkline.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:daily_vita/providers/wellness_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  DailyInsightSnapshot makeDay(
    DateTime date, {
    int score = 75,
    int calories = 2000,
    int water = 8,
    double sleep = 8.0,
    int workouts = 1,
    int workoutMinutes = 40,
    double? mood = 4.0,
    bool hasData = true,
    int calScore = 100,
    int waterScore = 100,
    int workoutScore = 100,
    int sleepScore = 100,
    int moodScore = 100,
  }) {
    return DailyInsightSnapshot(
      date: date,
      wellnessScore: score,
      calories: calories,
      waterGlasses: water,
      sleepHours: sleep,
      workoutsCount: workouts,
      workoutMinutes: workoutMinutes,
      moodAverage: mood,
      hasData: hasData,
      breakdown: WellnessBreakdown(
        total: score,
        caloriesScore: calScore,
        waterScore: waterScore,
        workoutScore: workoutScore,
        sleepScore: sleepScore,
        moodScore: moodScore,
      ),
    );
  }

  group('InsightService unit tests', () {
    const service = InsightService();
    final thursday = DateTime(2026, 12, 3); // Thursday

    test('handles completely missing data safely without crashing', () {
      final summary = service.buildFromRaw(
        now: DateTime(2026, 12, 4),
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        moods: const [],
        goals: null,
      );

      expect(summary.hasEnoughData, isFalse);
      expect(summary.thisWeek.averageScore, isNull);
      expect(summary.scoreDelta, isNull);
      expect(summary.insights, isEmpty);
      expect(
        summary.suggestion,
        'Log your first meal, glass of water, or workout to get started',
      );
    });

    test('triggers water, best day, and workout comparison rules', () {
      final thisWeek = List<DailyInsightSnapshot>.generate(7, (i) {
        final d = DateTime(2026, 11, 28).add(Duration(days: i));
        final isThu = d.day == thursday.day && d.month == thursday.month;
        return makeDay(
          d,
          score: isThu ? 84 : 72,
          water: i < 5 ? 8 : 4,
          workouts: i < 3 ? 1 : 0,
          workoutMinutes: i < 3 ? 35 : 0,
          sleep: 8.0,
          calories: 2000,
        );
      });
      final lastWeek = List<DailyInsightSnapshot>.generate(7, (i) {
        final d = DateTime(2026, 11, 21).add(Duration(days: i));
        return makeDay(
          d,
          score: 65,
          water: i < 3 ? 8 : 4,
          workouts: i < 2 ? 1 : 0,
          workoutMinutes: i < 2 ? 30 : 0,
        );
      });

      final summary = service.buildSummary(
        thisWeekDays: thisWeek,
        lastWeekDays: lastWeek,
      );

      expect(summary.hasEnoughData, isTrue);
      expect(summary.scoreDelta, isNotNull);
      expect(summary.insights, hasLength(3));
      expect(
        summary.insights[0],
        'You hit your water goal 5 of 7 days, up from 3',
      );
      expect(summary.insights[1], 'Your best day was Thursday (score 84)');
      expect(
        summary.insights[2],
        'You trained 3 times this week, one more than last week',
      );
    });

    test('triggers sleep under goal, calories around goal, and mood rules', () {
      final thisWeek = List<DailyInsightSnapshot>.generate(7, (i) {
        final d = DateTime(2026, 11, 28).add(Duration(days: i));
        return makeDay(
          d,
          score: 0,
          water: 0,
          workouts: 0,
          workoutMinutes: 0,
          sleep: 6.3333,
          calories: 2000,
          mood: 4.2,
          calScore: 100,
          waterScore: 0,
          workoutScore: 0,
          sleepScore: 79,
          moodScore: 100,
        );
      });
      final emptyLastWeek = List<DailyInsightSnapshot>.generate(
        7,
        (i) => makeDay(
          DateTime(2026, 11, 21).add(Duration(days: i)),
          hasData: false,
          score: 0,
          calories: 0,
          water: 0,
          sleep: 0,
          workouts: 0,
          workoutMinutes: 0,
          mood: null,
        ),
      );

      final summary = service.buildSummary(
        thisWeekDays: thisWeek,
        lastWeekDays: emptyLastWeek,
      );

      expect(summary.scoreDelta, isNull);
      expect(
        summary.insights[0],
        'Sleep averaged 6h 20m, about 1h 40m under your goal',
      );
      expect(
        summary.insights[1],
        'Calories averaged 2000 kcal, right around your goal',
      );
      expect(summary.insights[2], 'Mood averaged 4.2 / 5 this week');
    });

    test('suggestion rule table picks weakest component', () {
      final d = DateTime(2026, 12, 4);

      expect(
        service
            .buildSummary(
              thisWeekDays: [makeDay(d, workoutScore: 0)],
              lastWeekDays: const [],
            )
            .suggestion,
        'Try a 10-minute evening walk tonight',
      );
      expect(
        service
            .buildSummary(
              thisWeekDays: [makeDay(d, waterScore: 10)],
              lastWeekDays: const [],
            )
            .suggestion,
        'Keep a water bottle nearby for one extra glass today',
      );
      expect(
        service
            .buildSummary(
              thisWeekDays: [makeDay(d, sleepScore: 20)],
              lastWeekDays: const [],
            )
            .suggestion,
        'Start a 15-minute wind-down before bed tonight',
      );
      expect(
        service
            .buildSummary(
              thisWeekDays: [makeDay(d, calScore: 20)],
              lastWeekDays: const [],
            )
            .suggestion,
        "Plan tomorrow's breakfast tonight to stay steady",
      );
      expect(
        service
            .buildSummary(
              thisWeekDays: [makeDay(d, moodScore: 0)],
              lastWeekDays: const [],
            )
            .suggestion,
        'Take 30 seconds for a quick mood check-in today',
      );
    });
  });

  group('CelebrationService unit tests', () {
    test('allows at most one celebration per event per day', () async {
      final prefs = await SharedPreferences.getInstance();
      final day1 = DateTime(2026, 12, 4, 10, 0);
      final day2 = DateTime(2026, 12, 5, 10, 0);
      final service = CelebrationService(prefs);

      expect(
        await service.consumeIfEligible(
          CelebrationEvent.wellnessScore80,
          now: day1,
        ),
        isTrue,
      );
      expect(
        await service.consumeIfEligible(
          CelebrationEvent.wellnessScore80,
          now: day1,
        ),
        isFalse,
      );
      expect(
        await service.consumeIfEligible(
          CelebrationEvent.waterGoalMet,
          now: day1,
        ),
        isTrue,
      );
      expect(
        await service.consumeIfEligible(
          CelebrationEvent.wellnessScore80,
          now: day2,
        ),
        isTrue,
      );
    });
  });

  group('Insights & Celebrations widget tests', () {
    Widget wrapDashboard({
      required DashboardState state,
      required WeeklySummary summary,
    }) {
      return ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('u1'),
          dashboardStateProvider.overrideWith((ref) => Stream.value(state)),
          streakProvider.overrideWith(
            (ref) => Stream.value(
              const StreakResult(currentStreak: 2, bestStreak: 4),
            ),
          ),
          weeklySummaryProvider.overrideWith((ref) => Stream.value(summary)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      );
    }

    testWidgets('Your week card renders empty state when no data logged', (
      tester,
    ) async {
      const emptyState = DashboardState(
        greeting: 'Good morning',
        breakdown: WellnessBreakdown.empty(),
        scoreLabel: 'Getting started',
        currentStreak: 0,
        bestStreak: 0,
        caloriesConsumed: 0,
        calorieGoal: 2000,
        waterGlasses: 0,
        waterGoal: 8,
        sleepHours: null,
        sleepGoal: 8.0,
        moodScore: null,
        todayWorkout: null,
        latestWorkout: null,
        todayPlan: TodayPlanResolution(kind: TodayPlanKind.noPlan),
        hasAnyData: false,
      );
      final emptySummary = const InsightService().buildFromRaw(
        now: DateTime(2026, 12, 4),
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        moods: const [],
        goals: null,
      );

      await tester.pumpWidget(
        wrapDashboard(state: emptyState, summary: emptySummary),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Your week'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Your week'), findsOneWidget);
      expect(
        find.text('Log a few days to unlock your weekly summary'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Your week card renders score, sparkline, delta, and insight with data',
      (tester) async {
        const state = DashboardState(
          greeting: 'Good morning',
          breakdown: WellnessBreakdown(
            total: 78,
            caloriesScore: 100,
            waterScore: 100,
            workoutScore: 100,
            sleepScore: 100,
            moodScore: 100,
          ),
          scoreLabel: 'Strong',
          currentStreak: 3,
          bestStreak: 5,
          caloriesConsumed: 1950,
          calorieGoal: 2000,
          waterGlasses: 8,
          waterGoal: 8,
          sleepHours: 8.0,
          sleepGoal: 8.0,
          moodScore: 4,
          todayWorkout: null,
          latestWorkout: null,
          todayPlan: TodayPlanResolution(kind: TodayPlanKind.noPlan),
          hasAnyData: true,
        );

        final summary = WeeklySummary(
          thisWeek: WeeklyPeriodStats(
            averageScore: 81,
            workouts: 3,
            totalWorkoutMinutes: 120,
            averageCalories: 1950,
            averageWaterGlasses: 8.0,
            waterGoalHitDays: 5,
            averageSleepHours: 7.8,
            moodAverage: 4.2,
            daysWithData: 5,
            bestDayDate: DateTime(2026, 12, 3),
            bestDayScore: 88,
          ),
          lastWeek: const WeeklyPeriodStats(
            averageScore: 75,
            workouts: 2,
            totalWorkoutMinutes: 80,
            averageCalories: 1900,
            averageWaterGlasses: 6.5,
            waterGoalHitDays: 3,
            averageSleepHours: 7.0,
            moodAverage: 3.8,
            daysWithData: 5,
            bestDayDate: null,
            bestDayScore: null,
          ),
          scoreDelta: 6,
          dailyScoresThisWeek: const [70, 75, 80, 88, 78, 82, 84],
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8.0,
          insights: const ['You hit your water goal 5 of 7 days, up from 3'],
          suggestion: 'Try a 10-minute evening walk tonight',
        );

        await tester.pumpWidget(
          wrapDashboard(state: state, summary: summary),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Your week'),
          300,
          scrollable: find.byType(Scrollable).first,
        );

        expect(find.text('Your week'), findsOneWidget);
        expect(find.text('Avg 81'), findsOneWidget);
        expect(find.text('+6 vs last week'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
        expect(find.byType(WeeklySparkline), findsOneWidget);
        expect(find.text('See all'), findsOneWidget);
        expect(find.text('All daily goals complete!'), findsOneWidget);
      },
    );

    testWidgets(
      'CelebrationOverlay skips animation when disableAnimations is true',
      (tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => CelebrationOverlay.show(context),
                    child: const Text('Celebrate'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Celebrate'));
        await tester.pump();
        expect(find.byKey(const Key('celebration_burst_layer')), findsNothing);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'CelebrationOverlay plays burst when animations are enabled',
      (tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: false),
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => CelebrationOverlay.show(context),
                    child: const Text('Celebrate'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Celebrate'));
        await tester.pump();
        expect(
          find.byKey(const Key('celebration_burst_layer')),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(milliseconds: 1300));
        expect(find.byKey(const Key('celebration_burst_layer')), findsNothing);
      },
    );
  });
}
