import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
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
  });

  final Workout workout;
  final int exerciseCount;
  final int totalSets;

  String get summaryLine {
    if (workout.type == WorkoutType.cardio && exerciseCount == 0) {
      return '${workout.durationMin} min';
    }
    final exLabel = exerciseCount == 1 ? 'exercise' : 'exercises';
    final setsLabel = totalSets == 1 ? 'set' : 'sets';
    return '$exerciseCount $exLabel, $totalSets $setsLabel, ${workout.durationMin} min';
  }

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
        type: filter.selectedType,
      ),
      repo.watchExercisesForUser(userId),
      (workouts, exercises) {
        final countByWorkout = <String, int>{};
        final setsByWorkout = <String, int>{};
        for (final ex in exercises) {
          countByWorkout[ex.workoutId] =
              (countByWorkout[ex.workoutId] ?? 0) + 1;
          setsByWorkout[ex.workoutId] =
              (setsByWorkout[ex.workoutId] ?? 0) + ex.sets;
        }

        return workouts
            .map(
              (w) => WorkoutListItem(
                workout: w,
                exerciseCount: countByWorkout[w.id] ?? 0,
                totalSets: setsByWorkout[w.id] ?? 0,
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
