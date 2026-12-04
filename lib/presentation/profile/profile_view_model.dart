import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/units_formatter.dart';
import '../../data/local/app_database.dart';
import '../../data/sync/sync_service.dart';
import '../../domain/goal_calculator.dart';
import '../../providers/app_providers.dart';
import '../progress/progress_view_model.dart';

/// Immutable UI state for [ProfileScreen].
class ProfileState {
  const ProfileState({
    required this.displayName,
    required this.email,
    required this.initial,
    required this.goals,
    required this.calorieGoal,
    required this.waterGoal,
    required this.sleepGoal,
    this.bodyWeightKg,
    this.firstWeightKg,
    this.weightDeltaKg,
    this.weightEntryCount = 0,
    this.bmi,
    this.bmiCategory,
    required this.units,
    required this.themeMode,
    required this.reminders,
    required this.syncState,
  });

  final String displayName;
  final String email;
  final String initial;
  final UserGoal? goals;
  final int calorieGoal;
  final int waterGoal;
  final double sleepGoal;
  final double? bodyWeightKg;
  final double? firstWeightKg;
  final double? weightDeltaKg;
  final int weightEntryCount;
  final double? bmi;
  final String? bmiCategory;
  final UnitsPreference units;
  final ThemeMode themeMode;
  final ReminderSettings reminders;
  final SyncState syncState;
}

/// Streams the signed-in user's [UserGoal] from Drift.
final StreamProvider<UserGoal?> profileGoalsProvider =
    StreamProvider<UserGoal?>(retry: (_, _) => null, (ref) {
      final userId = ref.watch(currentUserIdProvider);
      if (userId == null) return Stream<UserGoal?>.value(null);
      return ref.watch(goalsRepositoryProvider).watchGoals(userId);
    });

/// Streams the signed-in user's [BodyMetric] entries ordered oldest-first.
final StreamProvider<List<BodyMetric>> profileBodyMetricsProvider =
    StreamProvider<List<BodyMetric>>(retry: (_, _) => null, (ref) {
      final userId = ref.watch(currentUserIdProvider);
      if (userId == null) return Stream<List<BodyMetric>>.value(const []);
      return ref.watch(bodyMetricsRepositoryProvider).watchAll(userId);
    });

/// Combines user, goals, body metrics, preferences, reminders, and sync info for [ProfileScreen].
final Provider<ProfileState> profileStateProvider = Provider<ProfileState>((
  ref,
) {
  final user = ref.watch(authStateProvider).value;
  final goals = ref.watch(profileGoalsProvider).value;
  final bodyMetrics = ref.watch(profileBodyMetricsProvider).value ?? const [];
  final units = ref.watch(unitsProvider);
  final themeMode = ref.watch(themeModeProvider);
  final reminders = ref.watch(reminderSettingsProvider);
  final syncState = ref.watch(syncStateProvider);

  final rawName = user?.displayName?.trim() ?? '';
  final email = user?.email?.trim() ?? '';
  final displayName = rawName.isNotEmpty
      ? rawName
      : (email.isNotEmpty ? email : 'DailyVita User');
  final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'D';

  final latestWeightKg = bodyMetrics.isNotEmpty
      ? bodyMetrics.last.weightKg
      : goals?.bodyWeightKg;
  final firstWeightKg = bodyMetrics.isNotEmpty
      ? bodyMetrics.first.weightKg
      : null;
  final deltaKg =
      (bodyMetrics.length >= 2 &&
          latestWeightKg != null &&
          firstWeightKg != null)
      ? ((latestWeightKg - firstWeightKg) * 10).round() / 10.0
      : null;

  double? bmi;
  String? bmiCategory;
  if (latestWeightKg != null &&
      goals?.heightCm != null &&
      goals!.heightCm! > 0) {
    final bmiRes = GoalCalculator.computeBmi(
      weightKg: latestWeightKg,
      heightCm: goals.heightCm!,
    );
    bmi = bmiRes.bmi;
    bmiCategory = bmiRes.category;
  }

  return ProfileState(
    displayName: displayName,
    email: email,
    initial: initial,
    goals: goals,
    calorieGoal: goals?.calorieGoal ?? 2000,
    waterGoal: goals?.waterGoal ?? 8,
    sleepGoal: goals?.sleepGoal ?? 8.0,
    bodyWeightKg: latestWeightKg,
    firstWeightKg: firstWeightKg,
    weightDeltaKg: deltaKg,
    weightEntryCount: bodyMetrics.length,
    bmi: bmi,
    bmiCategory: bmiCategory,
    units: units,
    themeMode: themeMode,
    reminders: reminders,
    syncState: syncState,
  );
});

/// ViewModel actions for [ProfileScreen].
class ProfileActions {
  const ProfileActions(this._ref);
  final Ref _ref;

  Future<Result<void>> updateDisplayName(String name) async {
    final result = await _ref
        .read(authRepositoryProvider)
        .updateDisplayName(name);
    return result.when(
      success: (_) {
        _ref.invalidate(authStateProvider);
        return const Success(null);
      },
      failure: Failure.new,
    );
  }

  Future<Result<String>> saveGoals({
    required int calorieGoal,
    required int waterGoal,
    required double sleepGoal,
    double? bodyWeightKg,
    bool updateBodyWeight = false,
  }) async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(
        AuthException('You need to be signed in to update daily goals.'),
      );
    }
    final existing = _ref.read(profileGoalsProvider).value;
    return _ref
        .read(goalsRepositoryProvider)
        .saveGoals(
          userId: userId,
          existing: existing,
          calorieGoal: calorieGoal,
          waterGoal: waterGoal,
          sleepGoal: sleepGoal,
          bodyWeightKg: bodyWeightKg,
          updateBodyWeight: updateBodyWeight,
        );
  }

  Future<Result<String>> logWeight({
    required double weightKg,
    required DateTime loggedAt,
  }) async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(
        AuthException('You need to be signed in to log weight.'),
      );
    }
    final res = await _ref
        .read(bodyMetricsRepositoryProvider)
        .logWeight(userId: userId, weightKg: weightKg, loggedAt: loggedAt);
    if (res.isSuccess) {
      final existing = _ref.read(profileGoalsProvider).value;
      if (existing != null) {
        await _ref
            .read(goalsRepositoryProvider)
            .saveGoals(
              userId: userId,
              existing: existing,
              calorieGoal: existing.calorieGoal,
              waterGoal: existing.waterGoal,
              sleepGoal: existing.sleepGoal,
              bodyWeightKg: weightKg,
              updateBodyWeight: true,
            );
      }
    }
    return res;
  }

  Future<void> setThemeMode(ThemeMode mode) {
    return _ref.read(themeModeProvider.notifier).setThemeMode(mode);
  }

  Future<void> setWeightUnit(WeightUnit unit) {
    return _ref.read(unitsProvider.notifier).setWeightUnit(unit);
  }

  Future<void> setDistanceUnit(DistanceUnit unit) {
    return _ref.read(unitsProvider.notifier).setDistanceUnit(unit);
  }

  /// Requests notification permission when enabling master reminders.
  /// Returns `false` if permission was denied.
  Future<bool> toggleMasterReminders(bool enabled) async {
    final current = _ref.read(reminderSettingsProvider);
    if (!enabled) {
      await _ref
          .read(reminderSettingsProvider.notifier)
          .updateSettings(current.copyWith(masterEnabled: false));
      return true;
    }

    final granted = await _ref
        .read(notificationServiceProvider)
        .requestPermission();
    if (!granted) {
      await _ref
          .read(reminderSettingsProvider.notifier)
          .updateSettings(
            current.copyWith(masterEnabled: false),
            syncNotifications: false,
          );
      return false;
    }

    await _ref
        .read(reminderSettingsProvider.notifier)
        .updateSettings(current.copyWith(masterEnabled: true));
    return true;
  }

  Future<void> updateReminderSettings(ReminderSettings next) {
    return _ref.read(reminderSettingsProvider.notifier).updateSettings(next);
  }

  Future<Result<void>> syncNow() async {
    try {
      await _ref.read(syncServiceProvider).syncNow();
      final syncState = _ref.read(syncStateProvider);
      if (syncState.status == SyncStatusPhase.offline) {
        return const Failure(
          NetworkException(
            'You are offline. Changes are saved locally and will sync when back online.',
          ),
        );
      }
      if (syncState.status == SyncStatusPhase.error) {
        return Failure(
          SyncException(
            syncState.lastError ??
                'Unable to sync right now. Please try again.',
          ),
        );
      }
      return const Success(null);
    } catch (error) {
      return Failure(
        SyncException('Unable to sync right now. Please try again.', error),
      );
    }
  }

  Future<Result<void>> logout() async {
    final result = await _ref.read(authRepositoryProvider).logout();
    if (result.isSuccess) {
      _ref.invalidate(progressRangeProvider);
      _ref.invalidate(progressMetricProvider);
    }
    return result;
  }

  static String formatLastSynced(DateTime? lastSyncedAt, {DateTime? now}) {
    if (lastSyncedAt == null) return 'Never';
    final diff = (now ?? DateTime.now()).difference(lastSyncedAt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} d ago';
  }
}

final Provider<ProfileActions> profileActionsProvider =
    Provider<ProfileActions>(ProfileActions.new);
