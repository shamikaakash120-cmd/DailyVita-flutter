// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'body_metrics_dao.dart';

// ignore_for_file: type=lint
mixin _$BodyMetricsDaoMixin on DatabaseAccessor<AppDatabase> {
  $BodyMetricsTable get bodyMetrics => attachedDatabase.bodyMetrics;
  BodyMetricsDaoManager get managers => BodyMetricsDaoManager(this);
}

class BodyMetricsDaoManager {
  final _$BodyMetricsDaoMixin _db;
  BodyMetricsDaoManager(this._db);
  $$BodyMetricsTableTableManager get bodyMetrics =>
      $$BodyMetricsTableTableManager(_db.attachedDatabase, _db.bodyMetrics);
}
