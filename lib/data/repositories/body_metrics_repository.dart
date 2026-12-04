import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/goal_calculator.dart';
import '../local/app_database.dart';
import '../local/daos/body_metrics_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for daily body weight tracking (one entry per day).
class BodyMetricsRepository {
  BodyMetricsRepository(
    this._dao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final BodyMetricsDao _dao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<BodyMetric>> watchAll(String userId) {
    return _dao.watchAll(userId);
  }

  Stream<BodyMetric?> watchLatest(String userId) {
    return _dao.watchLatest(userId);
  }

  Stream<List<BodyMetric>> watchInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return _dao.watchInRange(userId, start, end);
  }

  /// Logs a weight entry for the calendar day of [loggedAt], replacing any
  /// existing entry for that same day so at most one entry exists per day.
  Future<Result<String>> logWeight({
    required String userId,
    required double weightKg,
    required DateTime loggedAt,
  }) async {
    if (!weightKg.isFinite ||
        weightKg < GoalCalculator.minWeightKg ||
        weightKg > GoalCalculator.maxWeightKg) {
      return const Failure(
        ValidationException('Weight must be between 30 and 300 kg'),
      );
    }

    final roundedWeight = (weightKg * 10).round() / 10.0;
    final now = DateTime.now();

    return guardLocalWrite(
      write: () async {
        final existing = await _dao.getForDay(userId, loggedAt);
        final id = existing?.id ?? _uuid.v4();
        await _dao.upsertBodyMetric(
          BodyMetricsCompanion(
            id: Value(id),
            userId: Value(userId),
            weightKg: Value(roundedWeight),
            loggedAt: Value(loggedAt),
            createdAt: Value(existing?.createdAt ?? now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save weight entry locally.',
    );
  }

  Future<Result<void>> deleteEntry(String id) {
    return guardLocalWrite(
      write: () => _dao.softDelete(id),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete weight entry locally.',
    );
  }
}
