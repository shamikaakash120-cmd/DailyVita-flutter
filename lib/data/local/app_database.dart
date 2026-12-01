import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import 'daos/workout_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Primary offline-first SQLite database powered by Drift.
@DriftDatabase(
  tables: [Workouts, Meals, HabitLogs, MoodEntries],
  daos: [WorkoutDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, AppConstants.localDbName));
    return NativeDatabase.createInBackground(file);
  });
}
