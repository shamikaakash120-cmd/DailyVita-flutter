import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/notification_service.dart';
import '../core/utils/units_formatter.dart';
import '../data/local/app_database.dart';
import '../data/local/daos/body_metrics_dao.dart';
import '../data/local/daos/custom_foods_dao.dart';
import '../data/local/daos/habits_dao.dart';
import '../data/local/daos/meals_dao.dart';
import '../data/local/daos/mood_entries_dao.dart';
import '../data/local/daos/planned_meals_dao.dart';
import '../data/local/daos/set_logs_dao.dart';
import '../data/local/daos/sleep_logs_dao.dart';
import '../data/local/daos/user_goals_dao.dart';
import '../data/local/daos/water_logs_dao.dart';
import '../data/local/daos/weekly_plan_dao.dart';
import '../data/local/daos/workout_dao.dart';
import '../data/remote/firestore_body_metric_source.dart';
import '../data/remote/firestore_custom_food_source.dart';
import '../data/remote/firestore_goals_source.dart';
import '../data/remote/firestore_habit_completion_source.dart';
import '../data/remote/firestore_meal_source.dart';
import '../data/remote/firestore_mood_entry_source.dart';
import '../data/remote/firestore_planned_meal_source.dart';
import '../data/remote/firestore_set_log_source.dart';
import '../data/remote/firestore_sleep_log_source.dart';
import '../data/remote/firestore_water_log_source.dart';
import '../data/remote/firestore_weekly_plan_source.dart';
import '../data/remote/firestore_workout_exercise_source.dart';
import '../data/remote/firestore_workout_source.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/badge_repository.dart';
import '../data/repositories/body_metrics_repository.dart';
import '../data/repositories/custom_food_repository.dart';
import '../data/repositories/goals_repository.dart';
import '../data/repositories/habit_repository.dart';
import '../data/repositories/hydration_repository.dart';
import '../data/repositories/meal_repository.dart';
import '../data/repositories/mood_repository.dart';
import '../data/repositories/plan_repository.dart';
import '../data/repositories/planned_meal_repository.dart';
import '../data/repositories/routine_repository.dart';
import '../data/repositories/sleep_repository.dart';
import '../data/repositories/workout_repository.dart';
import '../data/sync/sync_service.dart';
import '../domain/insight_service.dart';
import '../domain/services/badge_service.dart';
import '../domain/services/celebration_service.dart';
import '../domain/services/wellness_score_service.dart';
import '../domain/weekly_plan_resolver.dart';

/// Injected at startup in `main.dart`; nullable fallback keeps unit/widget tests
/// isolated when SharedPreferences is not explicitly overridden.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

// ---------------------------------------------------------------------------
// Core Database & DAOs
// ---------------------------------------------------------------------------

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final workoutDaoProvider = Provider<WorkoutDao>(
  (ref) => ref.watch(appDatabaseProvider).workoutDao,
);
final mealsDaoProvider = Provider<MealsDao>(
  (ref) => ref.watch(appDatabaseProvider).mealsDao,
);
final waterLogsDaoProvider = Provider<WaterLogsDao>(
  (ref) => ref.watch(appDatabaseProvider).waterLogsDao,
);
final sleepLogsDaoProvider = Provider<SleepLogsDao>(
  (ref) => ref.watch(appDatabaseProvider).sleepLogsDao,
);
final moodEntriesDaoProvider = Provider<MoodEntriesDao>(
  (ref) => ref.watch(appDatabaseProvider).moodEntriesDao,
);
final habitsDaoProvider = Provider<HabitsDao>(
  (ref) => ref.watch(appDatabaseProvider).habitsDao,
);
final userGoalsDaoProvider = Provider<UserGoalsDao>(
  (ref) => ref.watch(appDatabaseProvider).userGoalsDao,
);
final bodyMetricsDaoProvider = Provider<BodyMetricsDao>(
  (ref) => ref.watch(appDatabaseProvider).bodyMetricsDao,
);
final setLogsDaoProvider = Provider<SetLogsDao>(
  (ref) => ref.watch(appDatabaseProvider).setLogsDao,
);
final weeklyPlanDaoProvider = Provider<WeeklyPlanDao>(
  (ref) => ref.watch(appDatabaseProvider).weeklyPlanDao,
);
final plannedMealsDaoProvider = Provider<PlannedMealsDao>(
  (ref) => ref.watch(appDatabaseProvider).plannedMealsDao,
);
final customFoodsDaoProvider = Provider<CustomFoodsDao>(
  (ref) => ref.watch(appDatabaseProvider).customFoodsDao,
);

// ---------------------------------------------------------------------------
// Firebase & Remote Sources
// ---------------------------------------------------------------------------

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final StreamProvider<User?> authStateProvider = StreamProvider<User?>((ref) {
  try {
    return ref.watch(authRepositoryProvider).authStateChanges;
  } catch (_) {
    // Gracefully emits null in unit/widget tests where Firebase is not initialized.
    return Stream<User?>.value(null);
  }
});

final Provider<String?> currentUserIdProvider = Provider<String?>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser != null) return authUser.uid;
  try {
    return ref.watch(firebaseAuthProvider).currentUser?.uid;
  } catch (_) {
    return null;
  }
});

final firestoreWorkoutSourceProvider = Provider<FirestoreWorkoutSource>(
  (ref) => FirestoreWorkoutSource(ref.watch(firestoreProvider)),
);
final firestoreWorkoutExerciseSourceProvider =
    Provider<FirestoreWorkoutExerciseSource>(
      (ref) => FirestoreWorkoutExerciseSource(ref.watch(firestoreProvider)),
    );
final firestoreMealSourceProvider = Provider<FirestoreMealSource>(
  (ref) => FirestoreMealSource(ref.watch(firestoreProvider)),
);
final firestoreWaterLogSourceProvider = Provider<FirestoreWaterLogSource>(
  (ref) => FirestoreWaterLogSource(ref.watch(firestoreProvider)),
);
final firestoreSleepLogSourceProvider = Provider<FirestoreSleepLogSource>(
  (ref) => FirestoreSleepLogSource(ref.watch(firestoreProvider)),
);
final firestoreMoodEntrySourceProvider = Provider<FirestoreMoodEntrySource>(
  (ref) => FirestoreMoodEntrySource(ref.watch(firestoreProvider)),
);
final firestoreHabitCompletionSourceProvider =
    Provider<FirestoreHabitCompletionSource>(
      (ref) => FirestoreHabitCompletionSource(ref.watch(firestoreProvider)),
    );
final firestoreGoalsSourceProvider = Provider<FirestoreGoalsSource>(
  (ref) => FirestoreGoalsSource(ref.watch(firestoreProvider)),
);
final firestoreBodyMetricSourceProvider = Provider<FirestoreBodyMetricSource>(
  (ref) => FirestoreBodyMetricSource(ref.watch(firestoreProvider)),
);
final firestoreSetLogSourceProvider = Provider<FirestoreSetLogSource>(
  (ref) => FirestoreSetLogSource(ref.watch(firestoreProvider)),
);
final firestoreWeeklyPlanSourceProvider = Provider<FirestoreWeeklyPlanSource>(
  (ref) => FirestoreWeeklyPlanSource(ref.watch(firestoreProvider)),
);
final firestorePlannedMealSourceProvider = Provider<FirestorePlannedMealSource>(
  (ref) => FirestorePlannedMealSource(ref.watch(firestoreProvider)),
);
final firestoreCustomFoodSourceProvider = Provider<FirestoreCustomFoodSource>(
  (ref) => FirestoreCustomFoodSource(ref.watch(firestoreProvider)),
);

// ---------------------------------------------------------------------------
// SyncState & SyncService
// ---------------------------------------------------------------------------

class SyncStateNotifier extends Notifier<SyncState> {
  @override
  SyncState build() => const SyncState();

  void update(SyncState next) => state = next;
}

final syncStateProvider = NotifierProvider<SyncStateNotifier, SyncState>(
  SyncStateNotifier.new,
);

final Provider<SyncService> syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    database: ref.watch(appDatabaseProvider),
    workoutSource: ref.watch(firestoreWorkoutSourceProvider),
    exerciseSource: ref.watch(firestoreWorkoutExerciseSourceProvider),
    mealSource: ref.watch(firestoreMealSourceProvider),
    waterSource: ref.watch(firestoreWaterLogSourceProvider),
    sleepSource: ref.watch(firestoreSleepLogSourceProvider),
    moodSource: ref.watch(firestoreMoodEntrySourceProvider),
    habitSource: ref.watch(firestoreHabitCompletionSourceProvider),
    goalsSource: ref.watch(firestoreGoalsSourceProvider),
    bodyMetricSource: ref.watch(firestoreBodyMetricSourceProvider),
    setLogSource: ref.watch(firestoreSetLogSourceProvider),
    weeklyPlanSource: ref.watch(firestoreWeeklyPlanSourceProvider),
    plannedMealSource: ref.watch(firestorePlannedMealSourceProvider),
    customFoodSource: ref.watch(firestoreCustomFoodSourceProvider),
    currentUserId: () => ref.read(currentUserIdProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    onStateChanged: (next) {
      ref.read(syncStateProvider.notifier).update(next);
    },
  );
  service.start();
  ref.onDispose(service.dispose);
  return service;
});

// ---------------------------------------------------------------------------
// Offline-First Repositories
// ---------------------------------------------------------------------------

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepository(
    ref.watch(workoutDaoProvider),
    setLogsDao: ref.watch(setLogsDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final mealRepositoryProvider = Provider<MealRepository>((ref) {
  return MealRepository(
    ref.watch(mealsDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final hydrationRepositoryProvider = Provider<HydrationRepository>((ref) {
  return HydrationRepository(
    ref.watch(waterLogsDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final sleepRepositoryProvider = Provider<SleepRepository>((ref) {
  return SleepRepository(
    ref.watch(sleepLogsDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final moodRepositoryProvider = Provider<MoodRepository>((ref) {
  return MoodRepository(
    ref.watch(moodEntriesDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository(
    ref.watch(habitsDaoProvider),
    onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
  );
});

final Provider<GoalsRepository> goalsRepositoryProvider =
    Provider<GoalsRepository>((ref) {
      return GoalsRepository(
        ref.watch(userGoalsDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final Provider<BodyMetricsRepository> bodyMetricsRepositoryProvider =
    Provider<BodyMetricsRepository>((ref) {
      return BodyMetricsRepository(
        ref.watch(bodyMetricsDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final Provider<RoutineRepository> routineRepositoryProvider =
    Provider<RoutineRepository>((ref) {
      return RoutineRepository(
        ref.watch(workoutDaoProvider),
        weeklyPlanDao: ref.watch(weeklyPlanDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final Provider<PlanRepository> planRepositoryProvider =
    Provider<PlanRepository>((ref) {
      return PlanRepository(
        ref.watch(weeklyPlanDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final Provider<PlannedMealRepository> plannedMealRepositoryProvider =
    Provider<PlannedMealRepository>((ref) {
      return PlannedMealRepository(
        ref.watch(appDatabaseProvider),
        ref.watch(plannedMealsDaoProvider),
        ref.watch(mealsDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final Provider<CustomFoodRepository> customFoodRepositoryProvider =
    Provider<CustomFoodRepository>((ref) {
      return CustomFoodRepository(
        ref.watch(customFoodsDaoProvider),
        onSyncRequested: () => ref.read(syncServiceProvider).syncNow(),
      );
    });

final StreamProvider<List<CustomFood>> customFoodsStreamProvider =
    StreamProvider<List<CustomFood>>((ref) {
      final userId = ref.watch(currentUserIdProvider);
      if (userId == null) return Stream<List<CustomFood>>.value(const []);
      return ref.watch(customFoodRepositoryProvider).watchCustomFoods(userId);
    });

final StreamProvider<List<PlannedMeal>> todayPlannedMealsStreamProvider =
    StreamProvider<List<PlannedMeal>>((ref) {
      final userId = ref.watch(currentUserIdProvider);
      if (userId == null) return Stream<List<PlannedMeal>>.value(const []);
      return ref
          .watch(plannedMealRepositoryProvider)
          .watchPlannedMealsForDay(userId, DateTime.now());
    });

final Provider<BadgeRepository> badgeRepositoryProvider =
    Provider<BadgeRepository>((ref) {
      return BadgeRepository(ref.watch(sharedPreferencesProvider));
    });

final Provider<BadgeService> badgeServiceProvider = Provider<BadgeService>((
  ref,
) {
  return const BadgeService();
});

final StreamProvider<bool> connectivityStreamProvider =
    StreamProvider<bool>((ref) async* {
      try {
        final connectivity = Connectivity();
        final initial = await connectivity.checkConnectivity();
        yield initial.any((r) => r != ConnectivityResult.none);
        await for (final results in connectivity.onConnectivityChanged) {
          yield results.any((r) => r != ConnectivityResult.none);
        }
      } catch (_) {
        yield true;
      }
    });

final Provider<bool> isOnlineProvider = Provider<bool>((ref) {
  return ref.watch(connectivityStreamProvider).value ?? true;
});

final Provider<InsightService> insightServiceProvider =
    Provider<InsightService>((ref) {
      return InsightService(
        scoreService: ref.watch(wellnessScoreServiceProvider),
      );
    });

final Provider<CelebrationService> celebrationServiceProvider =
    Provider<CelebrationService>((ref) {
      SharedPreferences? prefs;
      try {
        prefs = ref.watch(sharedPreferencesProvider);
      } catch (_) {
        prefs = null;
      }
      return CelebrationService(prefs);
    });

final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((ref) {
      return AuthRepository(
        ref.watch(firebaseAuthProvider),
        ref.watch(goalsRepositoryProvider),
        onLogout: () async {
          await ref.read(syncServiceProvider).dispose();
          await ref.read(notificationServiceProvider).cancelAll();
        },
      );
    });

// ---------------------------------------------------------------------------
// Auth ViewModel (AsyncNotifier)
// ---------------------------------------------------------------------------

enum AuthActionStatus { idle, loading, success, error }

class AuthNotifier extends AsyncNotifier<AuthActionStatus> {
  @override
  Future<AuthActionStatus> build() async => AuthActionStatus.idle;

  Future<bool> login({required String email, required String password}) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authRepositoryProvider)
        .login(email: email, password: password);
    return result.when(
      success: (_) {
        state = const AsyncData(AuthActionStatus.success);
        return true;
      },
      failure: (error) {
        state = AsyncError(error, StackTrace.current);
        return false;
      },
    );
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authRepositoryProvider)
        .register(name: name, email: email, password: password);
    return result.when(
      success: (_) {
        state = const AsyncData(AuthActionStatus.success);
        return true;
      },
      failure: (error) {
        state = AsyncError(error, StackTrace.current);
        return false;
      },
    );
  }

  Future<bool> sendPasswordReset(String email) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authRepositoryProvider)
        .sendPasswordReset(email);
    return result.when(
      success: (_) {
        state = const AsyncData(AuthActionStatus.success);
        return true;
      },
      failure: (error) {
        state = AsyncError(error, StackTrace.current);
        return false;
      },
    );
  }

  Future<void> logout() async {
    state = const AsyncLoading();
    final result = await ref.read(authRepositoryProvider).logout();
    result.when(
      success: (_) {
        state = const AsyncData(AuthActionStatus.idle);
      },
      failure: (error) {
        state = AsyncError(error, StackTrace.current);
      },
    );
  }
}

final authNotifierProvider =
    AsyncNotifierProvider<AuthNotifier, AuthActionStatus>(AuthNotifier.new);

// ---------------------------------------------------------------------------
// Domain Services & Theme
// ---------------------------------------------------------------------------

final wellnessScoreServiceProvider = Provider<WellnessScoreService>((ref) {
  return const WellnessScoreService();
});

/// Persists the user's [ThemeMode] selection in [SharedPreferences].
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _storageKey = 'daily_vita_theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs?.getString(_storageKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setString(_storageKey, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

// ---------------------------------------------------------------------------
// Units & Reminders
// ---------------------------------------------------------------------------

/// Persists display unit preferences (kg/lb, km/mi) in [SharedPreferences].
class UnitsNotifier extends Notifier<UnitsPreference> {
  static const String _weightKey = 'daily_vita_weight_unit';
  static const String _distanceKey = 'daily_vita_distance_unit';

  @override
  UnitsPreference build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final weightRaw = prefs?.getString(_weightKey);
    final distanceRaw = prefs?.getString(_distanceKey);
    return UnitsPreference(
      weightUnit: WeightUnit.values.firstWhere(
        (u) => u.name == weightRaw,
        orElse: () => WeightUnit.kg,
      ),
      distanceUnit: DistanceUnit.values.firstWhere(
        (u) => u.name == distanceRaw,
        orElse: () => DistanceUnit.km,
      ),
    );
  }

  Future<void> setWeightUnit(WeightUnit unit) async {
    state = state.copyWith(weightUnit: unit);
    await ref.read(sharedPreferencesProvider)?.setString(_weightKey, unit.name);
  }

  Future<void> setDistanceUnit(DistanceUnit unit) async {
    state = state.copyWith(distanceUnit: unit);
    await ref
        .read(sharedPreferencesProvider)
        ?.setString(_distanceKey, unit.name);
  }
}

final unitsProvider = NotifierProvider<UnitsNotifier, UnitsPreference>(
  UnitsNotifier.new,
);

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Persists reminder settings in [SharedPreferences] and syncs local schedules.
class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  static const String storageKey = 'daily_vita_reminder_settings';

  @override
  ReminderSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return ReminderSettings.decode(prefs?.getString(storageKey));
  }

  Future<void> updateSettings(
    ReminderSettings next, {
    bool syncNotifications = true,
  }) async {
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        ?.setString(storageKey, next.encode());
    if (syncNotifications) {
      final notificationService = ref.read(notificationServiceProvider);
      final userId = ref.read(currentUserIdProvider);
      String? plannedTitle;
      if (userId != null) {
        try {
          final plans = await ref
              .read(planRepositoryProvider)
              .watchPlan(userId)
              .first;
          if (!ref.mounted) return;
          final routines = await ref
              .read(routineRepositoryProvider)
              .watchRoutines(userId)
              .first;
          if (!ref.mounted) return;
          final resolved = WeeklyPlanResolver.resolveForDate(
            now: DateTime.now(),
            plans: plans,
            routines: routines,
            loggedWorkouts: const [],
          );
          plannedTitle = resolved.routine?.name;
        } catch (_) {
          plannedTitle = null;
        }
      }
      await notificationService.syncReminders(
        next,
        plannedWorkoutTitle: plannedTitle,
      );
    }
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );
