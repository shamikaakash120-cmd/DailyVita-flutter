import 'package:daily_vita/app/app.dart';
import 'package:daily_vita/domain/entities/wellness_snapshot.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WellnessScoreService computes a bounded 0-100 score', () {
    const service = WellnessScoreService();
    const snapshot = WellnessSnapshot(
      workoutMinutes: 30,
      workoutGoalMinutes: 30,
      waterMl: 2500,
      waterGoalMl: 2500,
      sleepHours: 8,
      sleepGoalHours: 8,
      caloriesConsumed: 2200,
      calorieGoal: 2200,
      moodScore: 5,
    );

    expect(service.calculateScore(snapshot), 100);
  });

  testWidgets('DailyVitaApp renders Dashboard on startup', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: DailyVitaApp()));
    await tester.pumpAndSettle();

    expect(find.text('DailyVita'), findsOneWidget);
    expect(find.text('Wellness Score'), findsOneWidget);
  });
}
