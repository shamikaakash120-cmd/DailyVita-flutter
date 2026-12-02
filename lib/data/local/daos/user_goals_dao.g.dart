// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_goals_dao.dart';

// ignore_for_file: type=lint
mixin _$UserGoalsDaoMixin on DatabaseAccessor<AppDatabase> {
  $UserGoalsTable get userGoals => attachedDatabase.userGoals;
  UserGoalsDaoManager get managers => UserGoalsDaoManager(this);
}

class UserGoalsDaoManager {
  final _$UserGoalsDaoMixin _db;
  UserGoalsDaoManager(this._db);
  $$UserGoalsTableTableManager get userGoals =>
      $$UserGoalsTableTableManager(_db.attachedDatabase, _db.userGoals);
}
