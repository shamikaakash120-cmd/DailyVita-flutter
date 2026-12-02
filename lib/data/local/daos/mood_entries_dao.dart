import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'mood_entries_dao.g.dart';

/// Data Access Object for mood & energy journal entries.
@DriftAccessor(tables: [MoodEntries])
class MoodEntriesDao extends DatabaseAccessor<AppDatabase>
    with _$MoodEntriesDaoMixin {
  MoodEntriesDao(super.db);

  Stream<List<MoodEntry>> watchMoodEntries(String userId) {
    return (select(moodEntries)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<MoodEntry>> watchMoodEntriesInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(moodEntries)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Future<void> insertMoodEntry(MoodEntriesCompanion entry) {
    return into(moodEntries).insert(entry);
  }

  Future<void> updateMoodEntry(MoodEntriesCompanion entry) {
    return into(moodEntries).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteMoodEntry(String id, {DateTime? deletedAt}) {
    return (update(moodEntries)..where((t) => t.id.equals(id))).write(
      MoodEntriesCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<MoodEntry>> getPendingSync(String userId) {
    return (select(moodEntries)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<void> markSynced(String id) {
    return (update(moodEntries)..where((t) => t.id.equals(id))).write(
      const MoodEntriesCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }
}
