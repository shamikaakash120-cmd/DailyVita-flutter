import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/weekly_plan_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for the user's Monday–Sunday weekly training plan.
class PlanRepository {
  PlanRepository(
    this._dao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final WeeklyPlanDao _dao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<WeeklyPlan>> watchPlan(String userId) {
    return _dao.watchPlan(userId);
  }

  Future<Result<String>> assignRoutine({
    required String userId,
    required int dayOfWeek,
    required String routineId,
  }) async {
    if (dayOfWeek < 1 || dayOfWeek > 7) {
      return const Failure(ValidationException('Day of week must be 1–7.'));
    }
    return _upsertDay(
      userId: userId,
      dayOfWeek: dayOfWeek,
      routineId: routineId,
    );
  }

  Future<Result<String>> markRestDay({
    required String userId,
    required int dayOfWeek,
  }) async {
    if (dayOfWeek < 1 || dayOfWeek > 7) {
      return const Failure(ValidationException('Day of week must be 1–7.'));
    }
    return _upsertDay(
      userId: userId,
      dayOfWeek: dayOfWeek,
      routineId: null,
    );
  }

  Future<Result<String>> _upsertDay({
    required String userId,
    required int dayOfWeek,
    required String? routineId,
  }) {
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        final existing = await _dao.getForDay(userId, dayOfWeek);
        final id = existing?.id ?? _uuid.v4();
        await _dao.upsertDay(
          WeeklyPlansCompanion(
            id: Value(id),
            userId: Value(userId),
            dayOfWeek: Value(dayOfWeek),
            routineId: Value(routineId),
            createdAt: Value(existing?.createdAt ?? now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update weekly plan.',
    );
  }

  Future<Result<void>> clearDay({
    required String userId,
    required int dayOfWeek,
  }) {
    return guardLocalWrite(
      write: () => _dao.softDeleteDay(userId, dayOfWeek),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to clear day from weekly plan.',
    );
  }

  Future<Result<void>> clearRoutineReferences({
    required String userId,
    required String routineId,
  }) {
    return guardLocalWrite(
      write: () => _dao.clearRoutineReferences(userId, routineId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to clean up routine references in plan.',
    );
  }
}
