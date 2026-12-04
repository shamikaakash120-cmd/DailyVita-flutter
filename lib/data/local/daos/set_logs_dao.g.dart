// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_logs_dao.dart';

// ignore_for_file: type=lint
mixin _$SetLogsDaoMixin on DatabaseAccessor<AppDatabase> {
  $SetLogsTable get setLogs => attachedDatabase.setLogs;
  $WorkoutExercisesTable get workoutExercises =>
      attachedDatabase.workoutExercises;
  SetLogsDaoManager get managers => SetLogsDaoManager(this);
}

class SetLogsDaoManager {
  final _$SetLogsDaoMixin _db;
  SetLogsDaoManager(this._db);
  $$SetLogsTableTableManager get setLogs =>
      $$SetLogsTableTableManager(_db.attachedDatabase, _db.setLogs);
  $$WorkoutExercisesTableTableManager get workoutExercises =>
      $$WorkoutExercisesTableTableManager(
        _db.attachedDatabase,
        _db.workoutExercises,
      );
}
