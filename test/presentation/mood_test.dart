import 'dart:async';

import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/repositories/mood_repository.dart';
import 'package:daily_vita/domain/entities/mood_level.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/mood/mood_screen.dart';
import 'package:daily_vita/presentation/mood/mood_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockMoodRepository extends Mock implements MoodRepository {}

MoodEntry _entry({
  required String id,
  required int mood,
  required int energy,
  required DateTime loggedAt,
  String? note,
}) {
  return MoodEntry(
    id: id,
    userId: 'u1',
    mood: mood,
    energy: energy,
    note: note,
    loggedAt: loggedAt,
    createdAt: loggedAt,
    updatedAt: loggedAt,
    syncStatus: SyncStatus.pending,
    isDeleted: false,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(DateTime(2026, 12, 2));
  });

  group('MoodLevel & Dashboard mood label mapping', () {
    test('maps 1-5 to Rough, Low, Okay, Good, Great and null to Not logged', () {
      expect(MoodLevel.labelFor(1), 'Rough');
      expect(MoodLevel.labelFor(2), 'Low');
      expect(MoodLevel.labelFor(3), 'Okay');
      expect(MoodLevel.labelFor(4), 'Good');
      expect(MoodLevel.labelFor(5), 'Great');
      expect(MoodLevel.labelFor(null), 'Not logged');

      expect(DashboardViewModel.formatMoodLabel(1), 'Rough');
      expect(DashboardViewModel.formatMoodLabel(5), 'Great');
      expect(DashboardViewModel.formatMoodLabel(null), 'Not logged');
    });
  });

  group('MoodViewModel unit tests', () {
    test('validateMoodSelection requires a mood between 1 and 5', () {
      expect(MoodViewModel.validateMoodSelection(null), 'Select how you feel');
      expect(MoodViewModel.validateMoodSelection(0), 'Select how you feel');
      expect(MoodViewModel.validateMoodSelection(6), 'Select how you feel');
      expect(MoodViewModel.validateMoodSelection(4), isNull);
    });

    test('calculate7DayAverages handles empty and normal data', () {
      final now = DateTime(2026, 12, 10, 12, 0);
      final empty = MoodViewModel.calculate7DayAverages(const [], now: now);
      expect(empty.hasData, isFalse);
      expect(empty.count, 0);

      final entries = [
        _entry(id: '1', mood: 5, energy: 4, loggedAt: DateTime(2026, 12, 10, 9)),
        _entry(id: '2', mood: 3, energy: 2, loggedAt: DateTime(2026, 12, 6, 9)),
        // Outside 7-day window (8 days ago)
        _entry(id: '3', mood: 1, energy: 1, loggedAt: DateTime(2026, 12, 2, 9)),
      ];
      final averages = MoodViewModel.calculate7DayAverages(entries, now: now);
      expect(averages.hasData, isTrue);
      expect(averages.count, 2);
      expect(averages.avgMood, 4.0);
      expect(averages.avgEnergy, 3.0);
    });
  });

  group('MoodRepository one-entry-per-day replacement', () {
    late AppDatabase db;
    late MoodRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = MoodRepository(db.moodEntriesDao);
    });

    tearDown(() async {
      await db.close();
    });

    test('saving twice on the same day updates the existing entry', () async {
      final day = DateTime(2026, 12, 2);

      final first = await repo.saveMoodForDay(
        userId: 'u1',
        mood: 3,
        energy: 3,
        note: 'Morning check-in',
        date: day,
      );
      expect(first, isA<Success<String>>());
      final firstId = (first as Success<String>).data;

      final second = await repo.saveMoodForDay(
        userId: 'u1',
        mood: 5,
        energy: 4,
        note: 'Feeling great now',
        date: day,
      );
      expect(second, isA<Success<String>>());
      expect((second as Success<String>).data, firstId);

      final all = await repo.watchMoodEntries('u1').first;
      expect(all.length, 1);
      expect(all.first.mood, 5);
      expect(all.first.energy, 4);
      expect(all.first.note, 'Feeling great now');
    });
  });

  group('MoodScreen widget tests', () {
    late MockMoodRepository mockRepo;

    setUp(() {
      mockRepo = MockMoodRepository();
      when(() => mockRepo.deleteMoodEntry(any()))
          .thenAnswer((_) async => const Success(null));
      when(() => mockRepo.restoreMoodEntry(any()))
          .thenAnswer((_) async => const Success(null));
    });

    Widget buildApp(Stream<List<MoodEntry>> entriesStream) {
      return ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('u1'),
          moodRepositoryProvider.overrideWithValue(mockRepo),
          moodEntriesStreamProvider.overrideWith((_) => entriesStream),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MoodScreen(),
        ),
      );
    }

    testWidgets('empty state appears when there are no entries', (tester) async {
      await tester.pumpWidget(buildApp(Stream.value(const <MoodEntry>[])));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('No entries yet. Log how you feel today.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        find.text('No entries yet. Log how you feel today.'),
        findsOneWidget,
      );
    });

    testWidgets('saving without a mood shows "Select how you feel"',
        (tester) async {
      await tester.pumpWidget(buildApp(Stream.value(const <MoodEntry>[])));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();

      expect(find.text('Select how you feel'), findsOneWidget);
      verifyNever(
        () => mockRepo.saveMoodForDay(
          userId: any(named: 'userId'),
          mood: any(named: 'mood'),
          energy: any(named: 'energy'),
          note: any(named: 'note'),
          date: any(named: 'date'),
        ),
      );
    });

    testWidgets('selecting a mood highlights it and saving twice updates instead of duplicating',
        (tester) async {
      final controller = StreamController<List<MoodEntry>>.broadcast();
      addTearDown(controller.close);

      when(
        () => mockRepo.saveMoodForDay(
          userId: any(named: 'userId'),
          mood: any(named: 'mood'),
          energy: any(named: 'energy'),
          note: any(named: 'note'),
          date: any(named: 'date'),
        ),
      ).thenAnswer((_) async => const Success('entry-1'));

      await tester.pumpWidget(buildApp(controller.stream));
      controller.add(const <MoodEntry>[]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Mood Good, selected'),
        findsOneWidget,
      );

      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();

      // Simulate Drift stream emitting the saved entry for today.
      controller.add([
        _entry(
          id: 'entry-1',
          mood: 4,
          energy: 3,
          loggedAt: DateTime.now(),
        ),
      ]);
      await tester.pumpAndSettle();

      // Button now reads "Update entry" and saving again updates the same day.
      expect(find.text('Update entry'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(MoodScreen)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Great'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update entry'));
      await tester.pumpAndSettle();

      verify(
        () => mockRepo.saveMoodForDay(
          userId: 'u1',
          mood: 4,
          energy: 3,
          note: any(named: 'note'),
          date: any(named: 'date'),
        ),
      ).called(1);
      verify(
        () => mockRepo.saveMoodForDay(
          userId: 'u1',
          mood: 5,
          energy: 3,
          note: any(named: 'note'),
          date: any(named: 'date'),
        ),
      ).called(1);
    });

    testWidgets('deleting an entry asks confirmation and shows Undo SnackBar',
        (tester) async {
      final now = DateTime.now();
      final entry = _entry(
        id: 'entry-1',
        mood: 4,
        energy: 4,
        loggedAt: now,
        note: 'Steady focus',
      );

      await tester.pumpWidget(buildApp(Stream.value([entry])));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byTooltip('Delete entry'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pumpAndSettle();

      expect(find.text('Delete mood entry?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(() => mockRepo.deleteMoodEntry('entry-1')).called(1);
      expect(find.text('Mood entry deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      verify(() => mockRepo.restoreMoodEntry('entry-1')).called(1);
    });
  });
}
