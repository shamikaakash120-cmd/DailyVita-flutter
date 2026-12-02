// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'water_logs_dao.dart';

// ignore_for_file: type=lint
mixin _$WaterLogsDaoMixin on DatabaseAccessor<AppDatabase> {
  $WaterLogsTable get waterLogs => attachedDatabase.waterLogs;
  WaterLogsDaoManager get managers => WaterLogsDaoManager(this);
}

class WaterLogsDaoManager {
  final _$WaterLogsDaoMixin _db;
  WaterLogsDaoManager(this._db);
  $$WaterLogsTableTableManager get waterLogs =>
      $$WaterLogsTableTableManager(_db.attachedDatabase, _db.waterLogs);
}
