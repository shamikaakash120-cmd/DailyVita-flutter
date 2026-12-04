import 'package:daily_vita/core/constants/food_library.dart';
import 'package:daily_vita/core/errors/app_exception.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/utils/units_formatter.dart';
import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/meals_dao.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/meal_model.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/meal_nutrition_scaler.dart';
import 'package:daily_vita/presentation/nutrition/meal_form_screen.dart';
import 'package:daily_vita/presentation/nutrition/nutrition_screen.dart';
import 'package:daily_vita/presentation/nutrition/nutrition_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MealNutritionScaler & UnitsFormatter', () {
    test('scales per 100g accurately with whole kcal and 1-decimal macros', () {
      final totals = MealNutritionScaler.scalePer100(
        amount: 150,
        caloriesPer100: 165,
        proteinPer100: 31,
        carbsPer100: 0,
        fatPer100: 3.6,
      );
      expect(totals.calories, 248);
      expect(totals.proteinG, 46.5);
      expect(totals.carbsG, 0.0);
      expect(totals.fatG, 5.4);

      expect(
        MealNutritionScaler.formatTotalSummary(
          amount: 150,
          unit: MealQuantityUnit.g,
          totals: totals,
        ),
        '150 g = 248 kcal, P 46.5 g, C 0 g, F 5.4 g',
      );
    });

    test('returns zeros for invalid amount and derives per-100 from totals', () {
      final zeroScaled = MealNutritionScaler.scalePer100(
        amount: 0,
        caloriesPer100: 200,
      );
      expect(zeroScaled.calories, 0);

      final derived = MealNutritionScaler.derivePer100FromTotals(
        amount: 200,
        totalCalories: 330,
        totalProteinG: 62,
        totalCarbsG: 0,
        totalFatG: 7.2,
      );
      expect(derived.calories, 165);
      expect(derived.protein, 31);
      expect(derived.fat, 3.6);
    });

    test('validates optional and required meal amounts', () {
      expect(FormValidators.mealAmount('', required: false), isNull);
      expect(
        FormValidators.mealAmount('', required: true),
        'Enter an amount between 1 and 5000',
      );
      expect(
        FormValidators.mealAmount('0', required: false),
        'Enter an amount between 1 and 5000',
      );
      expect(
        FormValidators.mealAmount('5001', required: false),
        'Enter an amount between 1 and 5000',
      );
      expect(FormValidators.mealAmount('87.5', required: true), isNull);
    });

    test('converts grams to oz and formats food grams by WeightUnit', () {
      expect(UnitsFormatter.gToOz(100), 3.5);
      expect(UnitsFormatter.ozToG(3.5), 99.2);
      expect(UnitsFormatter.formatFoodGrams(150, WeightUnit.kg), '150 g');
      expect(UnitsFormatter.formatFoodGrams(150, WeightUnit.lb), '5.3 oz');
    });
  });

  group('FoodLibrary', () {
    test('contains ~40 items including Sri Lankan dishes and supports search', () {
      expect(FoodLibrary.items.length, greaterThanOrEqualTo(35));
      final kottu = FoodLibrary.search(query: 'Kottu');
      expect(kottu.any((e) => e.name == 'Chicken kottu'), isTrue);
      final sriLankan = FoodLibrary.search(category: FoodCategory.sriLankan);
      expect(sriLankan.length, greaterThanOrEqualTo(8));
    });
  });

  group('MealModel & Drift v2->v3 migration', () {
    test('parses old Firestore document without quantity fields', () {
      final now = DateTime(2026, 12, 3, 12, 30);
      final model = MealModel.fromMap({
        'id': 'm1',
        'userId': 'u1',
        'name': 'Oatmeal',
        'mealType': 'breakfast',
        'calories': 250,
        'proteinG': 8.0,
        'carbsG': 45.0,
        'fatG': 4.0,
        'loggedAt': now.toIso8601String(),
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
      });
      expect(model.quantityAmount, isNull);
      expect(model.quantityUnit, isNull);
    });

    test('round-trips quantityAmount and quantityUnit in toMap/fromMap', () {
      final now = DateTime(2026, 12, 3, 12, 30);
      final model = MealModel(
        id: 'm2',
        userId: 'u1',
        name: 'Chicken breast',
        mealType: MealType.lunch,
        calories: 248,
        proteinG: 46.5,
        quantityAmount: 150,
        quantityUnit: MealQuantityUnit.g,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final map = model.toMap();
      expect(map['quantityAmount'], 150);
      expect(map['quantityUnit'], 'g');
      final decoded = MealModel.fromMap(map);
      expect(decoded.quantityAmount, 150);
      expect(decoded.quantityUnit, MealQuantityUnit.g);
    });

    test('migrates v2 meals to v3 preserving rows with null quantity', () async {
      final rawDb = sqlite3.sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE workouts (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          duration_min INTEGER NOT NULL,
          notes TEXT,
          performed_at INTEGER NOT NULL
        );
        CREATE TABLE workout_exercises (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          workout_id TEXT NOT NULL,
          name TEXT NOT NULL,
          exercise_type TEXT NOT NULL DEFAULT 'strength',
          sets INTEGER NOT NULL DEFAULT 0,
          reps INTEGER NOT NULL DEFAULT 0,
          weight_kg REAL NOT NULL DEFAULT 0,
          distance_km REAL,
          duration_min REAL,
          hold_seconds INTEGER,
          added_weight_kg REAL,
          order_index INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE meals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          protein_g REAL NOT NULL DEFAULT 0,
          carbs_g REAL NOT NULL DEFAULT 0,
          fat_g REAL NOT NULL DEFAULT 0,
          notes TEXT,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE water_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          glasses INTEGER NOT NULL,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE sleep_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          hours REAL NOT NULL,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE mood_entries (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          mood INTEGER NOT NULL,
          energy INTEGER NOT NULL,
          note TEXT,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE habit_completions (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          habit_id TEXT NOT NULL,
          completed INTEGER NOT NULL DEFAULT 1,
          date INTEGER NOT NULL
        );
        CREATE TABLE user_goals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          calorie_goal INTEGER NOT NULL DEFAULT 2000,
          water_goal INTEGER NOT NULL DEFAULT 8,
          sleep_goal REAL NOT NULL DEFAULT 8.0,
          body_weight_kg REAL
        );
        PRAGMA user_version = 2;
      ''');

      final ts = DateTime(2026, 12, 1, 8, 0).millisecondsSinceEpoch ~/ 1000;
      rawDb.execute(
        '''
        INSERT INTO meals (
          id, user_id, created_at, updated_at, is_deleted, sync_status,
          name, meal_type, calories, protein_g, carbs_g, fat_g, logged_at
        ) VALUES (
          'old-meal-1', 'u1', $ts, $ts, 0, 'synced',
          'Oatmeal', 'breakfast', 250, 8.0, 45.0, 4.0, $ts
        );
        ''',
      );

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(db.close);

      final meal = await db.mealsDao.getById('old-meal-1');
      expect(meal, isNotNull);
      expect(meal!.name, 'Oatmeal');
      expect(meal.calories, 250);
      expect(meal.quantityAmount, isNull);
      expect(meal.quantityUnit, isNull);
    });

    test('MealRepository validates quantityAmount bounds', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = MealRepository(MealsDao(db));

      final invalid = await repo.addMeal(
        userId: 'u1',
        name: 'Chicken breast',
        mealType: MealType.lunch,
        calories: 248,
        quantityAmount: 5001,
        quantityUnit: MealQuantityUnit.g,
        loggedAt: DateTime(2026, 12, 3, 12, 0),
      );
      expect(invalid.isFailure, isTrue);
      expect(invalid.errorOrNull, isA<ValidationException>());

      final valid = await repo.addMeal(
        userId: 'u1',
        name: 'Chicken breast',
        mealType: MealType.lunch,
        calories: 248,
        quantityAmount: 150,
        loggedAt: DateTime(2026, 12, 3, 12, 0),
      );
      expect(valid.isSuccess, isTrue);
      final saved = await repo.getMealById(valid.dataOrNull!);
      expect(saved?.quantityAmount, 150);
      expect(saved?.quantityUnit, MealQuantityUnit.g);
    });
  });

  group('Meal quantity & FoodPicker widget tests', () {
    testWidgets(
      'quick add Chicken breast scales 150g, portion shortcut & stepper update live, manual edit switches to Total',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light,
              home: const MealFormScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Chicken breast quick-add chip
        await tester.tap(find.text('Chicken breast'));
        await tester.pumpAndSettle();

        expect(
          find.text('150 g = 248 kcal, P 46.5 g, C 0 g, F 5.4 g'),
          findsOneWidget,
        );

        // Tap portion shortcut '200'
        await tester.tap(find.text('200'));
        await tester.pumpAndSettle();
        expect(
          find.text('200 g = 330 kcal, P 62 g, C 0 g, F 7.2 g'),
          findsOneWidget,
        );

        // Tap '+' stepper (+10 g -> 210 g)
        await tester.tap(find.byTooltip('Increase amount'));
        await tester.pumpAndSettle();
        expect(
          find.text('210 g = 347 kcal, P 65.1 g, C 0 g, F 7.6 g'),
          findsOneWidget,
        );

        // Enter amount 0 -> validation error on Save
        await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 150'), '0');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save meal'));
        await tester.pumpAndSettle();
        expect(find.text('Enter an amount between 1 and 5000'), findsOneWidget);

        // Switch to Total mode
        await tester.ensureVisible(find.text('Total'));
        await tester.tap(find.text('Total'));
        await tester.pumpAndSettle();
        expect(find.text('Calories (kcal)'), findsOneWidget);
      },
    );

    testWidgets('Browse foods opens FoodPickerSheet and searches Sri Lankan food',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MealFormScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Browse foods'));
      await tester.pumpAndSettle();

      expect(find.text('Browse foods'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Search foods (e.g. Chicken, Kottu, Dhal)...',
        ),
        'Kottu',
      );
      await tester.pumpAndSettle();

      expect(find.text('Chicken kottu'), findsOneWidget);
      await tester.tap(find.text('Chicken kottu'));
      await tester.pumpAndSettle();

      // Form populated with Chicken kottu (300 g)
      expect(find.text('300 g = 585 kcal, P 28.5 g, C 66 g, F 22.5 g'), findsOneWidget);
    });

    testWidgets('NutritionScreen renders meal with amount and legacy meal without amount',
        (tester) async {
      final now = DateTime(2026, 12, 3, 12, 30);
      final dayState = NutritionViewModel.buildState(
        selectedDate: now,
        goals: null,
        meals: [
          Meal(
            id: 'm1',
            userId: 'u1',
            name: 'Chicken breast',
            mealType: MealType.lunch,
            calories: 248,
            proteinG: 46.5,
            carbsG: 0,
            fatG: 5.4,
            quantityAmount: 150,
            quantityUnit: MealQuantityUnit.g,
            notes: null,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.synced,
          ),
          Meal(
            id: 'm2',
            userId: 'u1',
            name: 'Oatmeal',
            mealType: MealType.breakfast,
            calories: 250,
            proteinG: 8,
            carbsG: 45,
            fatG: 4,
            quantityAmount: null,
            quantityUnit: null,
            notes: null,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.synced,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nutritionDayProvider.overrideWith((ref) => Stream.value(dayState)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NutritionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chicken breast, 150 g'), findsOneWidget);
      expect(find.text('Oatmeal'), findsOneWidget);
      expect(find.text('Total food today: 150 g'), findsOneWidget);
    });
  });
}
