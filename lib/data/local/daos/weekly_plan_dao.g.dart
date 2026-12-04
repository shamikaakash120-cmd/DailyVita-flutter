// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weekly_plan_dao.dart';

// ignore_for_file: type=lint
mixin _$WeeklyPlanDaoMixin on DatabaseAccessor<AppDatabase> {
  $WeeklyPlansTable get weeklyPlans => attachedDatabase.weeklyPlans;
  WeeklyPlanDaoManager get managers => WeeklyPlanDaoManager(this);
}

class WeeklyPlanDaoManager {
  final _$WeeklyPlanDaoMixin _db;
  WeeklyPlanDaoManager(this._db);
  $$WeeklyPlansTableTableManager get weeklyPlans =>
      $$WeeklyPlansTableTableManager(_db.attachedDatabase, _db.weeklyPlans);
}
