import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local/app_database.dart';
import '../data/remote/firestore_workout_source.dart';
import '../data/repositories/workout_repository.dart';
import '../data/sync/sync_service.dart';
import '../domain/services/wellness_score_service.dart';

/// Injected at startup in `main.dart`; nullable fallback keeps unit/widget tests
/// isolated when SharedPreferences is not explicitly overridden.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return WorkoutRepository(db.workoutDao);
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final firestore = ref.watch(firestoreProvider);
  return SyncService(db.workoutDao, FirestoreWorkoutSource(firestore));
});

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

/// UI-facing synchronization state rendered by `VitaSyncChip`.
enum SyncStateStatus { synced, syncing, offline, pending }

class SyncUiState {
  const SyncUiState({required this.status, this.pendingCount = 0});

  final SyncStateStatus status;
  final int pendingCount;
}

/// Tracks connectivity and pending local writes for `VitaSyncChip`.
class SyncStatusNotifier extends Notifier<SyncUiState> {
  @override
  SyncUiState build() {
    final subscription = Connectivity().onConnectivityChanged.listen((results) {
      final offline =
          results.isEmpty || results.every((r) => r == ConnectivityResult.none);
      if (offline) {
        state = SyncUiState(
          status: SyncStateStatus.offline,
          pendingCount: state.pendingCount,
        );
      } else if (state.status == SyncStateStatus.offline) {
        state = SyncUiState(
          status: state.pendingCount > 0
              ? SyncStateStatus.pending
              : SyncStateStatus.synced,
          pendingCount: state.pendingCount,
        );
      }
    });
    ref.onDispose(subscription.cancel);
    return const SyncUiState(status: SyncStateStatus.synced);
  }

  void setStatus(SyncStateStatus status, {int? pendingCount}) {
    state = SyncUiState(
      status: status,
      pendingCount: pendingCount ?? state.pendingCount,
    );
  }
}

final syncStatusProvider = NotifierProvider<SyncStatusNotifier, SyncUiState>(
  SyncStatusNotifier.new,
);
