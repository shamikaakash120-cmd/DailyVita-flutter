// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'planned_meals_dao.dart';

// ignore_for_file: type=lint
mixin _$PlannedMealsDaoMixin on DatabaseAccessor<AppDatabase> {
  $PlannedMealsTable get plannedMeals => attachedDatabase.plannedMeals;
  PlannedMealsDaoManager get managers => PlannedMealsDaoManager(this);
}

class PlannedMealsDaoManager {
  final _$PlannedMealsDaoMixin _db;
  PlannedMealsDaoManager(this._db);
  $$PlannedMealsTableTableManager get plannedMeals =>
      $$PlannedMealsTableTableManager(_db.attachedDatabase, _db.plannedMeals);
}
