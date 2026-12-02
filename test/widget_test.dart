import 'package:daily_vita/app/app.dart';
import 'package:daily_vita/domain/entities/wellness_snapshot.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/gallery/component_gallery_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('ThemeModeNotifier persists selected ThemeMode in SharedPreferences',
      () async {
    SharedPreferences.setMockInitialValues({
      'daily_vita_theme_mode': 'dark',
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.dark);

    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.light);
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(prefs.getString('daily_vita_theme_mode'), 'light');
  });

  testWidgets('DailyVitaApp redirects signed-out users to LoginScreen',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: DailyVitaApp()));
    await tester.pumpAndSettle();

    expect(find.text('DailyVita'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('ComponentGalleryScreen renders all core widgets',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ComponentGalleryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Component Gallery'), findsOneWidget);
    expect(find.bySemanticsLabel('Wellness score 72 of 100'), findsOneWidget);
    expect(find.text('7 day streak'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Filled Primary'), 200);
    expect(find.text('Filled Primary'), findsOneWidget);
    expect(find.text('Outlined Secondary'), findsOneWidget);
    expect(find.text('Destructive Action'), findsOneWidget);
  });
}
