import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/goal_calculator.dart';
import 'package:daily_vita/domain/meal_nutrition_scaler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Default test timestamp used by deterministic test builders.
final DateTime kTestNow = DateTime(2026, 12, 4, 10, 0);

Workout makeWorkout({
  String id = 'w-1',
  String userId = 'u1',
  String name = 'Morning Strength',
  WorkoutType type = WorkoutType.strength,
  int durationMin = 45,
  String? notes,
  DateTime? performedAt,
  bool isRoutine = false,
  bool isDeleted = false,
  SyncStatus syncStatus = SyncStatus.synced,
}) {
  final ts = performedAt ?? kTestNow;
  return Workout(
    id: id,
    userId: userId,
    name: name,
    type: type,
    durationMin: durationMin,
    notes: notes,
    performedAt: ts,
    isRoutine: isRoutine,
    createdAt: ts,
    updatedAt: ts,
    isDeleted: isDeleted,
    syncStatus: syncStatus,
  );
}

Meal makeMeal({
  String id = 'm-1',
  String userId = 'u1',
  String name = 'Chicken breast',
  MealType mealType = MealType.lunch,
  int calories = 250,
  double proteinG = 46.5,
  double carbsG = 0.0,
  double fatG = 5.4,
  double? quantityAmount = 150,
  MealQuantityUnit? quantityUnit = MealQuantityUnit.g,
  String? notes,
  DateTime? loggedAt,
  bool isDeleted = false,
  SyncStatus syncStatus = SyncStatus.synced,
}) {
  final ts = loggedAt ?? kTestNow;
  return Meal(
    id: id,
    userId: userId,
    name: name,
    mealType: mealType,
    calories: calories,
    proteinG: proteinG,
    carbsG: carbsG,
    fatG: fatG,
    quantityAmount: quantityAmount,
    quantityUnit: quantityUnit,
    notes: notes,
    loggedAt: ts,
    createdAt: ts,
    updatedAt: ts,
    isDeleted: isDeleted,
    syncStatus: syncStatus,
  );
}

WaterLog makeWaterLog({
  String id = 'wl-1',
  String userId = 'u1',
  int glasses = 1,
  DateTime? loggedAt,
}) {
  final ts = loggedAt ?? kTestNow;
  return WaterLog(
    id: id,
    userId: userId,
    glasses: glasses,
    loggedAt: ts,
    createdAt: ts,
    updatedAt: ts,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

SleepLog makeSleepLog({
  String id = 'sl-1',
  String userId = 'u1',
  double hours = 8.0,
  DateTime? loggedAt,
}) {
  final ts = loggedAt ?? kTestNow;
  return SleepLog(
    id: id,
    userId: userId,
    hours: hours,
    loggedAt: ts,
    createdAt: ts,
    updatedAt: ts,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

MoodEntry makeMoodEntry({
  String id = 'me-1',
  String userId = 'u1',
  int mood = 4,
  int energy = 4,
  String? note,
  DateTime? loggedAt,
}) {
  final ts = loggedAt ?? kTestNow;
  return MoodEntry(
    id: id,
    userId: userId,
    mood: mood,
    energy: energy,
    note: note,
    loggedAt: ts,
    createdAt: ts,
    updatedAt: ts,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

UserGoal makeUserGoal({
  String id = 'g-1',
  String userId = 'u1',
  int calorieGoal = 2000,
  int waterGoal = 8,
  double sleepGoal = 8.0,
  double? bodyWeightKg = 70.0,
  int? proteinGoalG = 140,
  int? carbsGoalG = 220,
  int? fatGoalG = 60,
  UserSex? sex = UserSex.male,
  int? birthYear = 1998,
  double? heightCm = 175,
  ActivityLevel? activityLevel = ActivityLevel.moderate,
  GoalType? goalType = GoalType.maintain,
  bool onboardingDone = true,
}) {
  return UserGoal(
    id: id,
    userId: userId,
    calorieGoal: calorieGoal,
    waterGoal: waterGoal,
    sleepGoal: sleepGoal,
    bodyWeightKg: bodyWeightKg,
    proteinGoalG: proteinGoalG,
    carbsGoalG: carbsGoalG,
    fatGoalG: fatGoalG,
    sex: sex,
    birthYear: birthYear,
    heightCm: heightCm,
    activityLevel: activityLevel,
    goalType: goalType,
    onboardingDone: onboardingDone,
    createdAt: kTestNow,
    updatedAt: kTestNow,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

PlannedMeal makePlannedMeal({
  String id = 'pm-1',
  String userId = 'u1',
  DateTime? plannedDate,
  MealType mealType = MealType.lunch,
  String name = 'Rice & Chicken',
  double? quantityAmount = 250,
  MealQuantityUnit? quantityUnit = MealQuantityUnit.g,
  int calories = 450,
  double proteinG = 35,
  double carbsG = 50,
  double fatG = 10,
  PlannedMealStatus status = PlannedMealStatus.planned,
  String? loggedMealId,
}) {
  final ts = plannedDate ?? DateTime(kTestNow.year, kTestNow.month, kTestNow.day);
  return PlannedMeal(
    id: id,
    userId: userId,
    plannedDate: ts,
    mealType: mealType,
    name: name,
    quantityAmount: quantityAmount,
    quantityUnit: quantityUnit,
    calories: calories,
    proteinG: proteinG,
    carbsG: carbsG,
    fatG: fatG,
    status: status,
    loggedMealId: loggedMealId,
    createdAt: kTestNow,
    updatedAt: kTestNow,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

CustomFood makeCustomFood({
  String id = 'cf-1',
  String userId = 'u1',
  String name = 'Homemade Oats',
  double caloriesPer100 = 380,
  double proteinPer100 = 13,
  double carbsPer100 = 67,
  double fatPer100 = 7,
  double defaultAmount = 60,
  MealQuantityUnit unit = MealQuantityUnit.g,
  bool isFavorite = false,
}) {
  return CustomFood(
    id: id,
    userId: userId,
    name: name,
    caloriesPer100: caloriesPer100,
    proteinPer100: proteinPer100,
    carbsPer100: carbsPer100,
    fatPer100: fatPer100,
    defaultAmount: defaultAmount,
    unit: unit,
    isFavorite: isFavorite,
    createdAt: kTestNow,
    updatedAt: kTestNow,
    isDeleted: false,
    syncStatus: SyncStatus.synced,
  );
}

/// Pumps [child] inside a [ProviderScope] + [MaterialApp] (or [MaterialApp.router]
/// when [router] is provided) using [AppTheme].
Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  dynamic overrides = const [],
  GoRouter? router,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides],
      child: router != null
          ? MaterialApp.router(
              theme: theme ?? AppTheme.light,
              routerConfig: router,
            )
          : MaterialApp(
              theme: theme ?? AppTheme.light,
              home: child,
            ),
    ),
  );
}
