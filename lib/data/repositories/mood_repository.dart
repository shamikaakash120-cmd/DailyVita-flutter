import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/mood_entries_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for mood and energy journal entries.
class MoodRepository {
  MoodRepository(
    this._moodEntriesDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final MoodEntriesDao _moodEntriesDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<MoodEntry>> watchMoodEntries(String userId) {
    return _moodEntriesDao.watchMoodEntries(userId);
  }

  Stream<List<MoodEntry>> watchMoodEntriesForDay(String userId, DateTime day) {
    return _moodEntriesDao.watchMoodEntriesInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<Result<String>> addMoodEntry({
    required String userId,
    required int mood,
    required int energy,
    String? note,
    required DateTime loggedAt,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _moodEntriesDao.insertMoodEntry(
          MoodEntriesCompanion.insert(
            id: id,
            userId: userId,
            mood: mood,
            energy: energy,
            note: Value(note?.trim()),
            loggedAt: loggedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save mood entry locally.',
    );
  }

  Future<Result<void>> updateMoodEntry({
    required MoodEntry existing,
    required int mood,
    required int energy,
    String? note,
    required DateTime loggedAt,
  }) {
    return guardLocalWrite(
      write: () => _moodEntriesDao.updateMoodEntry(
        MoodEntriesCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          mood: Value(mood),
          energy: Value(energy),
          note: Value(note?.trim()),
          loggedAt: Value(loggedAt),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update mood entry locally.',
    );
  }

  Future<Result<void>> deleteMoodEntry(String entryId) {
    return guardLocalWrite(
      write: () => _moodEntriesDao.softDeleteMoodEntry(entryId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete mood entry locally.',
    );
  }

  Future<Result<void>> restoreMoodEntry(String entryId) {
    return guardLocalWrite(
      write: () => _moodEntriesDao.restoreMoodEntry(entryId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore mood entry locally.',
    );
  }

  /// Inserts or replaces the single mood entry for [date] (one entry per day).
  Future<Result<String>> saveMoodForDay({
    required String userId,
    required int mood,
    required int energy,
    String? note,
    required DateTime date,
  }) {
    final normalizedDate = AppDateUtils.isSameDay(date, DateTime.now())
        ? DateTime.now()
        : DateTime(date.year, date.month, date.day, 12);

    return guardLocalWrite(
      write: () async {
        final existingForDay = await watchMoodEntriesForDay(userId, date).first;
        final trimmedNote =
            (note == null || note.trim().isEmpty) ? null : note.trim();

        if (existingForDay.isNotEmpty) {
          final primary = existingForDay.first;
          await _moodEntriesDao.updateMoodEntry(
            MoodEntriesCompanion(
              id: Value(primary.id),
              userId: Value(primary.userId),
              mood: Value(mood),
              energy: Value(energy),
              note: Value(trimmedNote),
              loggedAt: Value(normalizedDate),
              createdAt: Value(primary.createdAt),
              updatedAt: Value(DateTime.now()),
              isDeleted: const Value(false),
              syncStatus: const Value(SyncStatus.pending),
            ),
          );
          for (final extra in existingForDay.skip(1)) {
            await _moodEntriesDao.softDeleteMoodEntry(extra.id);
          }
          return primary.id;
        }

        final id = _uuid.v4();
        final now = DateTime.now();
        await _moodEntriesDao.insertMoodEntry(
          MoodEntriesCompanion.insert(
            id: id,
            userId: userId,
            mood: mood,
            energy: energy,
            note: Value(trimmedNote),
            loggedAt: normalizedDate,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save mood entry locally.',
    );
  }
}
