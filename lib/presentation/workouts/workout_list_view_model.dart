import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/units_formatter.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/exercise_type.dart';
import '../../providers/app_providers.dart';

/// Filter parameters for [WorkoutListViewModel].
class WorkoutFilterState {
  const WorkoutFilterState({
    this.searchQuery = '',
    this.selectedType,
  });

  final String searchQuery;
  final WorkoutType? selectedType;

  bool get hasActiveFilter =>
      searchQuery.trim().isNotEmpty || selectedType != null;

  WorkoutFilterState copyWith({
    String? searchQuery,
    WorkoutType? selectedType,
    bool clearType = false,
  }) {
    return WorkoutFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedType: clearType ? null : (selectedType ?? this.selectedType),
    );
  }
}

/// Manages debounced search query and category chip selection for Workouts.
class WorkoutListFilterNotifier extends Notifier<WorkoutFilterState> {
  Timer? _debounce;

  @override
  WorkoutFilterState build() {
    ref.onDispose(() => _debounce?.cancel());
    return const WorkoutFilterState();
  }

  void setSearchQuery(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      state = state.copyWith(searchQuery: query);
    });
  }

  void setSearchQueryImmediate(String query) {
    _debounce?.cancel();
    state = state.copyWith(searchQuery: query);
  }

  void setType(WorkoutType? type) {
    if (type == null) {
      state = state.copyWith(clearType: true);
    } else {
      state = state.copyWith(selectedType: type);
    }
  }

  void clearFilters() {
    _debounce?.cancel();
    state = const WorkoutFilterState();
  }
}

final NotifierProvider<WorkoutListFilterNotifier, WorkoutFilterState>
    workoutListFilterProvider =
    NotifierProvider<WorkoutListFilterNotifier, WorkoutFilterState>(
  WorkoutListFilterNotifier.new,
);

/// Display model for a workout card on the Train tab.
class WorkoutListItem {
  const WorkoutListItem({
    required this.workout,
    required this.exerciseCount,
    required this.totalSets,
    this.totalDistanceKm = 0.0,
    this.distanceDurationMin = 0.0,
    this.hasDistance = false,
    this.hasSets = false,
  });

  final Workout workout;
  final int exerciseCount;
  final int totalSets;
  final double totalDistanceKm;
  final double distanceDurationMin;
  final bool hasDistance;
  final bool hasSets;

  String summaryLineFor(DistanceUnit distanceUnit) {
    if (hasDistance && !hasSets && totalDistanceKm > 0) {
      final distText =
          UnitsFormatter.formatDistanceDecimal(totalDistanceKm, distanceUnit);
      final durMin = distanceDurationMin > 0
          ? distanceDurationMin.round()
          : workout.durationMin;
      final pace = UnitsFormatter.formatPace(
        totalDistanceKm,
        durMin.toDouble(),
        distanceUnit,
      );
      if (pace.isEmpty) {
        return '$distText in $durMin min';
      }
      return '$distText in $durMin min, $pace';
    }

    if (hasDistance && totalDistanceKm > 0 && hasSets) {
      final exLabel = exerciseCount == 1 ? 'exercise' : 'exercises';
      final distText =
          UnitsFormatter.formatDistanceDecimal(totalDistanceKm, distanceUnit);
      return '$exerciseCount $exLabel, $distText, ${workout.durationMin} min';
    }

    if (workout.type == WorkoutType.cardio && exerciseCount == 0) {
      return '${workout.durationMin} min';
    }

    if (exerciseCount == 0) {
      return '${workout.durationMin} min';
    }

    final exLabel = exerciseCount == 1 ? 'exercise' : 'exercises';
    if (totalSets > 0) {
      final setsLabel = totalSets == 1 ? 'set' : 'sets';
      return '$exerciseCount $exLabel, $totalSets $setsLabel, ${workout.durationMin} min';
    }
    return '$exerciseCount $exLabel, ${workout.durationMin} min';
  }

  String get summaryLine => summaryLineFor(DistanceUnit.km);

  String relativeDate({DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    final target = AppDateUtils.startOfDay(workout.performedAt);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEE, d MMM').format(workout.performedAt);
  }
}

/// Reactive stream of filtered [WorkoutListItem]s from Drift.
final StreamProvider<List<WorkoutListItem>> workoutListProvider =
    StreamProvider<List<WorkoutListItem>>(
  retry: (_, _) => null,
  (ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return Stream<List<WorkoutListItem>>.value(const []);
    }

    final filter = ref.watch(workoutListFilterProvider);
    final repo = ref.watch(workoutRepositoryProvider);

    return _combineTwo<List<Workout>, List<WorkoutExercise>,
        List<WorkoutListItem>>(
      repo.watchWorkouts(
        userId,
        query: filter.searchQuery,
        type: filter.selectedType == WorkoutType.bodyweight
            ? null
            : filter.selectedType,
      ),
      repo.watchExercisesForUser(userId),
      (workouts, exercises) {
        final filteredWorkouts = filter.selectedType == WorkoutType.bodyweight
            ? workouts
                .where(
                  (w) =>
                      w.type == WorkoutType.bodyweight ||
                      w.type == WorkoutType.home,
                )
                .toList()
            : workouts;

        final countByWorkout = <String, int>{};
        final setsByWorkout = <String, int>{};
        final distanceByWorkout = <String, double>{};
        final distDurByWorkout = <String, double>{};
        final hasDistanceByWorkout = <String, bool>{};
        final hasSetsByWorkout = <String, bool>{};

        for (final ex in exercises) {
          countByWorkout[ex.workoutId] =
              (countByWorkout[ex.workoutId] ?? 0) + 1;
          setsByWorkout[ex.workoutId] =
              (setsByWorkout[ex.workoutId] ?? 0) + ex.sets;
          if (ex.sets > 0) {
            hasSetsByWorkout[ex.workoutId] = true;
          }
          if (ex.exerciseType == ExerciseType.distance &&
              (ex.distanceKm ?? 0) > 0) {
            hasDistanceByWorkout[ex.workoutId] = true;
            distanceByWorkout[ex.workoutId] =
                (distanceByWorkout[ex.workoutId] ?? 0.0) + ex.distanceKm!;
            distDurByWorkout[ex.workoutId] =
                (distDurByWorkout[ex.workoutId] ?? 0.0) +
                    (ex.durationMin ?? 0.0);
          }
        }

        return filteredWorkouts
            .map(
              (w) => WorkoutListItem(
                workout: w,
                exerciseCount: countByWorkout[w.id] ?? 0,
                totalSets: setsByWorkout[w.id] ?? 0,
                totalDistanceKm: distanceByWorkout[w.id] ?? 0.0,
                distanceDurationMin: distDurByWorkout[w.id] ?? 0.0,
                hasDistance: hasDistanceByWorkout[w.id] ?? false,
                hasSets: hasSetsByWorkout[w.id] ?? false,
              ),
            )
            .toList();
      },
    );
  },
);

class WorkoutListActions {
  const WorkoutListActions(this._ref);

  final Ref _ref;

  Future<Result<void>> deleteWorkout(String workoutId) {
    return _ref.read(workoutRepositoryProvider).deleteWorkout(workoutId);
  }

  Future<Result<void>> restoreWorkout(String workoutId) {
    return _ref.read(workoutRepositoryProvider).restoreWorkout(workoutId);
  }
}

final Provider<WorkoutListActions> workoutListActionsProvider =
    Provider<WorkoutListActions>((ref) => WorkoutListActions(ref));

Stream<R> _combineTwo<A, B, R>(
  Stream<A> sA,
  Stream<B> sB,
  R Function(A, B) combiner,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  A? latestA;
  B? latestB;
  var hasA = false;
  var hasB = false;

  void tryEmit() {
    if (hasA && hasB && !controller.isClosed) {
      controller.add(combiner(latestA as A, latestB as B));
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subA = sA.listen((v) {
        latestA = v;
        hasA = true;
        tryEmit();
      }, onError: controller.addError);
      subB = sB.listen((v) {
        latestB = v;
        hasB = true;
        tryEmit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );

  return controller.stream;
}
