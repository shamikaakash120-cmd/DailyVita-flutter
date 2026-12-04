import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/services/notification_service.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/utils/units_formatter.dart';
import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/repositories/auth_repository.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/presentation/profile/profile_screen.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/workouts/workout_form_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

class MockSyncService extends Mock implements SyncService {}

class MockNotificationService extends Mock implements NotificationService {}

class MockUser extends Mock implements User {}

void main() {
  setUpAll(() {
    registerFallbackValue(const ReminderSettings());
  });

  group('Goal validators unit tests', () {
    test('calorieGoal enforces 800-6000 whole number', () {
      expect(FormValidators.calorieGoal('799'), isNotNull);
      expect(FormValidators.calorieGoal('6001'), isNotNull);
      expect(FormValidators.calorieGoal('2000.5'), isNotNull);
      expect(FormValidators.calorieGoal('2000'), isNull);
    });

    test('waterGoal enforces 1-20 whole number', () {
      expect(FormValidators.waterGoal('0'), isNotNull);
      expect(FormValidators.waterGoal('21'), isNotNull);
      expect(FormValidators.waterGoal('8'), isNull);
    });

    test('sleepGoal enforces 4-12 hours in 0.5 steps', () {
      expect(FormValidators.sleepGoal(3.5), isNotNull);
      expect(FormValidators.sleepGoal(12.5), isNotNull);
      expect(FormValidators.sleepGoal(7.3), isNotNull);
      expect(FormValidators.sleepGoal(7.5), isNull);
    });
  });

  group('UnitsFormatter unit tests', () {
    test('converts kg to lb and back with rounding', () {
      expect(UnitsFormatter.kgToDisplay(100, WeightUnit.lb), 220.5);
      expect(UnitsFormatter.displayToKg(220.5, WeightUnit.lb), 100.02);
      expect(UnitsFormatter.formatWeight(80, WeightUnit.kg), '80 kg');
      expect(UnitsFormatter.formatWeight(100, WeightUnit.lb), '220.5 lb');
    });

    test('converts km to mi and formats', () {
      expect(UnitsFormatter.kmToDisplay(10, DistanceUnit.mi), 6.2);
      expect(UnitsFormatter.formatDistance(10, DistanceUnit.mi), '6.2 mi');
      expect(UnitsFormatter.formatDistance(5, DistanceUnit.km), '5 km');
    });
  });

  group('ReminderSettings serialization unit tests', () {
    test('encodes and decodes settings round-trip', () {
      const original = ReminderSettings(
        masterEnabled: true,
        waterEnabled: false,
        workoutEnabled: true,
        workoutTime: ReminderTime(hour: 18, minute: 15),
        mealsEnabled: true,
        mealsTime: ReminderTime(hour: 21, minute: 0),
      );

      final decoded = ReminderSettings.decode(original.encode());
      expect(decoded, original);
    });

    test('falls back to defaults on malformed payload', () {
      final decoded = ReminderSettings.decode('{bad json');
      expect(decoded, const ReminderSettings());
    });
  });

  group('ProfileScreen widget tests', () {
    late MockAuthRepository mockAuth;
    late MockGoalsRepository mockGoals;
    late MockSyncService mockSync;
    late MockNotificationService mockNotifications;
    late MockUser mockUser;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();

      mockAuth = MockAuthRepository();
      mockGoals = MockGoalsRepository();
      mockSync = MockSyncService();
      mockNotifications = MockNotificationService();
      mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex Morgan');
      when(() => mockUser.email).thenReturn('alex@example.com');
      when(() => mockGoals.watchGoals('u1'))
          .thenAnswer((_) => Stream<UserGoal?>.value(null));
      when(() => mockSync.syncNow()).thenAnswer((_) async {});
      when(() => mockAuth.logout()).thenAnswer((_) async => const Success(null));
      when(() => mockNotifications.requestPermission())
          .thenAnswer((_) async => true);
      when(() => mockNotifications.syncReminders(any()))
          .thenAnswer((_) async {});
    });

    Widget buildTestApp({Widget? extra}) {
      return ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((_) => Stream.value(mockUser)),
          currentUserIdProvider.overrideWithValue('u1'),
          authRepositoryProvider.overrideWithValue(mockAuth),
          goalsRepositoryProvider.overrideWithValue(mockGoals),
          syncServiceProvider.overrideWithValue(mockSync),
          notificationServiceProvider.overrideWithValue(mockNotifications),
          profileBodyMetricsProvider
              .overrideWith((_) => Stream.value(const <BodyMetric>[])),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: extra == null
                  ? const ProfileScreen()
                  : Column(
                      children: [
                        const Expanded(child: ProfileScreen()),
                        extra,
                      ],
                    ),
            );
          },
        ),
      );
    }

    testWidgets('saving an invalid calorie goal shows an inline error',
        (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Calories'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '200');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(
        find.text('Enter a whole number between 800 and 6000'),
        findsOneWidget,
      );
      verifyNever(
        () => mockGoals.saveGoals(
          userId: any(named: 'userId'),
          existing: any(named: 'existing'),
          calorieGoal: any(named: 'calorieGoal'),
          waterGoal: any(named: 'waterGoal'),
          sleepGoal: any(named: 'sleepGoal'),
        ),
      );
    });

    testWidgets('changing dark mode updates themeModeProvider and MaterialApp',
        (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Dark'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Dark'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
    });

    testWidgets('changing units updates how exercise weight is displayed',
        (tester) async {
      const draft = ExerciseDraft(
        name: 'Squat',
        sets: 3,
        reps: 5,
        weightKg: 100,
      );

      await tester.pumpWidget(
        buildTestApp(
          extra: Consumer(
            builder: (context, ref, _) {
              final unit = ref.watch(unitsProvider).weightUnit;
              return Text(draft.formattedSummary(unit));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 sets x 5 reps, 100 kg'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('lb'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('lb'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('lb'));
      await tester.pumpAndSettle();

      expect(find.text('3 sets x 5 reps, 220.5 lb'), findsOneWidget);
    });

    testWidgets('turning Reminders on calls requestPermission once',
        (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Reminders'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Reminders'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reminders'));
      await tester.pumpAndSettle();

      verify(() => mockNotifications.requestPermission()).called(1);
    });

    testWidgets('"Sync now" calls SyncService.syncNow() once', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Sync now'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Sync now'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();

      verify(() => mockSync.syncNow()).called(1);
    });

    testWidgets('"Log out" shows confirmation dialog and calls logout only after confirming',
        (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Log out'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Log out'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Log out?'), findsOneWidget);
      verifyNever(() => mockAuth.logout());

      await tester.tap(find.text('Log out').last);
      await tester.pumpAndSettle();

      verify(() => mockAuth.logout()).called(1);
    });
  });
}
