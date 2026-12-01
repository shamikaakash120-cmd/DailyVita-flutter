import 'package:drift/drift.dart';

/// Offline-first sync columns included on every health record table.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Workouts extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get category => text()();
  IntColumn get durationMinutes => integer()();
  IntColumn get caloriesBurned => integer()();
  DateTimeColumn get performedAt => dateTime()();
  TextColumn get notes => text().nullable()();
}

class Meals extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get mealType => text()();
  IntColumn get calories => integer()();
  RealColumn get proteinGrams => real().withDefault(const Constant(0))();
  RealColumn get carbsGrams => real().withDefault(const Constant(0))();
  RealColumn get fatGrams => real().withDefault(const Constant(0))();
  DateTimeColumn get loggedAt => dateTime()();
}

class HabitLogs extends Table with SyncColumns {
  DateTimeColumn get date => dateTime()();
  IntColumn get waterMl => integer().withDefault(const Constant(0))();
  RealColumn get sleepHours => real().withDefault(const Constant(0))();
  IntColumn get steps => integer().withDefault(const Constant(0))();
}

class MoodEntries extends Table with SyncColumns {
  IntColumn get score => integer()();
  TextColumn get tags => text().withDefault(const Constant(''))();
  TextColumn get note => text().nullable()();
  DateTimeColumn get loggedAt => dateTime()();
}
