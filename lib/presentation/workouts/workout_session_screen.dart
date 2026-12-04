import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/units_formatter.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_loader.dart';
import '../../domain/exercise_type.dart';
import '../../domain/services/celebration_service.dart';
import '../../domain/workout_session_calculator.dart';
import '../../providers/app_providers.dart';
import '../widgets/celebration_overlay.dart';
import 'workout_session_view_model.dart';

/// Active workout session screen (`/workouts/:id/session`).
class WorkoutSessionScreen extends ConsumerStatefulWidget {
  const WorkoutSessionScreen({
    super.key,
    required this.workoutId,
  });

  final String workoutId;

  @override
  ConsumerState<WorkoutSessionScreen> createState() =>
      _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  Future<bool> _confirmLeave() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard workout session?'),
        content: const Text(
          'Your current session progress will be discarded unless you save it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep going'),
          ),
          VitaButton(
            label: 'Discard',
            variant: VitaButtonVariant.destructive,
            fullWidth: false,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  void _popScreen() {
    if (!mounted) return;
    if (GoRouter.maybeOf(context) != null) {
      context.pop();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _handleBack() async {
    final discard = await _confirmLeave();
    if (!discard || !mounted) return;
    await ref
        .read(workoutSessionProvider(widget.workoutId).notifier)
        .discardWorkout();
    _popScreen();
  }

  Future<void> _handleSave() async {
    final notifier =
        ref.read(workoutSessionProvider(widget.workoutId).notifier);
    final res = await notifier.saveWorkout();
    if (!mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Workout session saved')),
        );
        _popScreen();
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  Future<void> _handleDiscard() async {
    await ref
        .read(workoutSessionProvider(widget.workoutId).notifier)
        .discardWorkout();
    _popScreen();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(workoutSessionProvider(widget.workoutId));
    final notifier =
        ref.read(workoutSessionProvider(widget.workoutId).notifier);
    final units = ref.watch(unitsProvider);

    ref.listen<WorkoutSessionState>(
      workoutSessionProvider(widget.workoutId),
      (prev, next) {
        final hadPr = prev?.exercises.any(
              (e) => e.sets.any((s) => s.isPersonalBest),
            ) ??
            false;
        final hasPr = next.exercises.any(
          (e) => e.sets.any((s) => s.isPersonalBest),
        );
        if (!hadPr && hasPr) {
          ref
              .read(celebrationServiceProvider)
              .consumeIfEligible(CelebrationEvent.newPr)
              .then((ok) {
            if (ok && context.mounted) {
              CelebrationOverlay.show(context);
            }
          });
        }
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (state.showSummary) {
          notifier.closeSummary();
          return;
        }
        await _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close session',
            onPressed: state.isSaving
                ? null
                : () {
                    if (state.showSummary) {
                      notifier.closeSummary();
                    } else {
                      _handleBack();
                    }
                  },
            icon: Icon(
              state.showSummary ? Icons.arrow_back_outlined : Icons.close,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.workout?.name ?? 'Workout session',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                WorkoutSessionCalculator.formatMmSs(state.elapsedSec),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            if (!state.isLoading &&
                state.loadError == null &&
                !state.showSummary)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton(
                  onPressed: notifier.openSummary,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      AppConstants.minTouchTarget,
                      AppConstants.minTouchTarget,
                    ),
                  ),
                  child: const Text('Finish'),
                ),
              ),
          ],
        ),
        bottomNavigationBar: state.restTimer.isActive && !state.showSummary
            ? _RestTimerBar(
                timer: state.restTimer,
                onMinus15: () => notifier.adjustRestTimer(-15),
                onPlus15: () => notifier.adjustRestTimer(15),
                onSkip: notifier.skipRestTimer,
              )
            : null,
        body: SafeArea(
          child: state.isLoading
              ? const VitaLoader(message: 'Starting workout...')
              : state.loadError != null
                  ? VitaErrorView(
                      title: 'Not found',
                      message: state.loadError!,
                      onRetry: () => ref.invalidate(
                        workoutSessionProvider(widget.workoutId),
                      ),
                      onGoBack: () => context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                    )
                  : state.showSummary
                      ? _SessionSummaryView(
                          summary: notifier.computeSummary(),
                          units: units,
                          isSaving: state.isSaving,
                          onSave: _handleSave,
                          onDiscard: _handleDiscard,
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppConstants.pagePadding,
                                8,
                                AppConstants.pagePadding,
                                8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${state.completedSets} of ${state.totalSets} sets completed',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        '${(state.progress * 100).round()}%',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: colors.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: state.progress,
                                      minHeight: 6,
                                      backgroundColor: colors.primaryContainer,
                                      color: colors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  AppConstants.pagePadding,
                                  8,
                                  AppConstants.pagePadding,
                                  24,
                                ),
                                itemCount: state.exercises.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, exIndex) {
                                  final exState = state.exercises[exIndex];
                                  return _SessionExerciseCard(
                                    exIndex: exIndex,
                                    exState: exState,
                                    units: units,
                                    onToggleExpand: () =>
                                        notifier.toggleExpanded(exIndex),
                                    onAddSet: () => notifier.addSet(exIndex),
                                    onUpdateFields: (
                                      setIdx, {
                                      reps,
                                      weight,
                                      distance,
                                    }) =>
                                        notifier.updateSetFields(
                                      exIndex,
                                      setIdx,
                                      repsText: reps,
                                      weightText: weight,
                                      distanceText: distance,
                                    ),
                                    onToggleTimer: (setIdx) => notifier
                                        .toggleExerciseTimer(exIndex, setIdx),
                                    onResetTimer: (setIdx) => notifier
                                        .resetExerciseTimer(exIndex, setIdx),
                                    onToggleComplete: (setIdx) {
                                      final err = notifier.toggleSetCompleted(
                                        exIndex,
                                        setIdx,
                                      );
                                      if (err != null && context.mounted) {
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            SnackBar(
                                              content: Text(err),
                                              backgroundColor: colors.error,
                                            ),
                                          );
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
        ),
      ),
    );
  }
}

class _SessionExerciseCard extends StatelessWidget {
  const _SessionExerciseCard({
    required this.exIndex,
    required this.exState,
    required this.units,
    required this.onToggleExpand,
    required this.onAddSet,
    required this.onUpdateFields,
    required this.onToggleTimer,
    required this.onResetTimer,
    required this.onToggleComplete,
  });

  final int exIndex;
  final SessionExerciseState exState;
  final UnitsPreference units;
  final VoidCallback onToggleExpand;
  final VoidCallback onAddSet;
  final void Function(
    int setIndex, {
    String? reps,
    String? weight,
    String? distance,
  }) onUpdateFields;
  final ValueChanged<int> onToggleTimer;
  final ValueChanged<int> onResetTimer;
  final ValueChanged<int> onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = exState.exercise.exerciseType;

    return VitaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exState.exercise.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${exState.completedCount}/${exState.sets.length} completed',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    exState.isExpanded
                        ? Icons.expand_less_outlined
                        : Icons.expand_more_outlined,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (exState.isExpanded) ...[
            const SizedBox(height: 12),
            if (type == ExerciseType.strength ||
                type == ExerciseType.bodyweight) ...[
              Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      'Set',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Previous',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Reps',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: Text(
                      units.weightUnit.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 60),
                ],
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < exState.sets.length; i++)
                _StrengthSetRow(
                  row: exState.sets[i],
                  onChangedReps: (v) => onUpdateFields(i, reps: v),
                  onChangedWeight: (v) => onUpdateFields(i, weight: v),
                  onToggleComplete: () => onToggleComplete(i),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onAddSet,
                  icon: const Icon(Icons.add_outlined, size: 18),
                  label: const Text('+ Add set'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      AppConstants.minTouchTarget,
                      AppConstants.minTouchTarget,
                    ),
                  ),
                ),
              ),
            ] else if (type == ExerciseType.distance) ...[
              _DistanceRow(
                row: exState.sets.first,
                distanceUnit: units.distanceUnit,
                onChangedDistance: (v) => onUpdateFields(0, distance: v),
                onToggleTimer: () => onToggleTimer(0),
                onResetTimer: () => onResetTimer(0),
                onToggleComplete: () => onToggleComplete(0),
              ),
            ] else ...[
              _TimedRow(
                row: exState.sets.first,
                onToggleTimer: () => onToggleTimer(0),
                onResetTimer: () => onResetTimer(0),
                onToggleComplete: () => onToggleComplete(0),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StrengthSetRow extends StatelessWidget {
  const _StrengthSetRow({
    required this.row,
    required this.onChangedReps,
    required this.onChangedWeight,
    required this.onToggleComplete,
  });

  final SessionSetRowState row;
  final ValueChanged<String> onChangedReps;
  final ValueChanged<String> onChangedWeight;
  final VoidCallback onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  '${row.setIndex + 1}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  row.previousLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: row.repsText,
                  enabled: !row.completed,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  onChanged: onChangedReps,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: row.weightText,
                  enabled: !row.completed,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  onChanged: onChangedWeight,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                toggled: row.completed,
                label: 'Complete set ${row.setIndex + 1}',
                child: InkWell(
                  onTap: onToggleComplete,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: row.completed
                          ? colors.primary
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.check_outlined,
                      color: row.completed
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (row.isPersonalBest)
            Padding(
              padding: const EdgeInsets.only(left: 34, top: 4),
              child: Chip(
                label: const Text('New PR'),
                avatar: Icon(
                  Icons.emoji_events_outlined,
                  size: 16,
                  color: colors.primary,
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor: colors.primaryContainer,
              ),
            ),
        ],
      ),
    );
  }
}

class _DistanceRow extends StatelessWidget {
  const _DistanceRow({
    required this.row,
    required this.distanceUnit,
    required this.onChangedDistance,
    required this.onToggleTimer,
    required this.onResetTimer,
    required this.onToggleComplete,
  });

  final SessionSetRowState row;
  final DistanceUnit distanceUnit;
  final ValueChanged<String> onChangedDistance;
  final VoidCallback onToggleTimer;
  final VoidCallback onResetTimer;
  final VoidCallback onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final rawDist = double.tryParse(row.distanceText.trim()) ?? 0.0;
    final distKm = UnitsFormatter.displayToKm(rawDist, distanceUnit);
    final pace = UnitsFormatter.formatPace(
      distKm,
      row.durationSec / 60.0,
      distanceUnit,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Previous: ${row.previousLabel}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                initialValue: row.distanceText,
                enabled: !row.completed,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: onChangedDistance,
                decoration: InputDecoration(
                  labelText: 'Distance (${distanceUnit.label})',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  WorkoutSessionCalculator.formatMmSs(row.durationSec),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (pace.isNotEmpty)
                  Text(
                    pace,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: row.completed ? null : onToggleTimer,
              icon: Icon(
                row.isTimerRunning ? Icons.pause : Icons.play_arrow_outlined,
              ),
              label: Text(row.isTimerRunning ? 'Stop' : 'Start'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppConstants.minTouchTarget),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: row.completed ? null : onResetTimer,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppConstants.minTouchTarget),
              ),
              child: const Text('Reset'),
            ),
            const Spacer(),
            Semantics(
              button: true,
              toggled: row.completed,
              label: 'Complete distance exercise',
              child: InkWell(
                onTap: onToggleComplete,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: row.completed
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.check_outlined,
                    color: row.completed
                        ? colors.onPrimary
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (row.isPersonalBest)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Chip(
              label: const Text('New PR'),
              avatar: Icon(
                Icons.emoji_events_outlined,
                size: 16,
                color: colors.primary,
              ),
              visualDensity: VisualDensity.compact,
              backgroundColor: colors.primaryContainer,
            ),
          ),
      ],
    );
  }
}

class _TimedRow extends StatelessWidget {
  const _TimedRow({
    required this.row,
    required this.onToggleTimer,
    required this.onResetTimer,
    required this.onToggleComplete,
  });

  final SessionSetRowState row;
  final VoidCallback onToggleTimer;
  final VoidCallback onResetTimer;
  final VoidCallback onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Previous: ${row.previousLabel}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              WorkoutSessionCalculator.formatMmSs(row.durationSec),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: row.completed ? null : onToggleTimer,
              icon: Icon(
                row.isTimerRunning ? Icons.pause : Icons.play_arrow_outlined,
              ),
              label: Text(row.isTimerRunning ? 'Pause' : 'Start'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppConstants.minTouchTarget),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: row.completed ? null : onResetTimer,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppConstants.minTouchTarget),
              ),
              child: const Text('Reset'),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              toggled: row.completed,
              label: 'Complete timed exercise',
              child: InkWell(
                onTap: onToggleComplete,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: row.completed
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.check_outlined,
                    color: row.completed
                        ? colors.onPrimary
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RestTimerBar extends StatelessWidget {
  const _RestTimerBar({
    required this.timer,
    required this.onMinus15,
    required this.onPlus15,
    required this.onSkip,
  });

  final RestTimerState timer;
  final VoidCallback onMinus15;
  final VoidCallback onPlus15;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      elevation: 8,
      color: colors.surface,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.pagePadding,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: timer.progress,
                      strokeWidth: 4,
                      backgroundColor: colors.primaryContainer,
                      color: colors.primary,
                    ),
                    Text(
                      '${timer.remainingSec}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Rest ${WorkoutSessionCalculator.formatMmSs(timer.remainingSec)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onMinus15,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: const Text('-15s'),
              ),
              TextButton(
                onPressed: onPlus15,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: const Text('+15s'),
              ),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: const Text('Skip'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionSummaryView extends StatelessWidget {
  const _SessionSummaryView({
    required this.summary,
    required this.units,
    required this.isSaving,
    required this.onSave,
    required this.onDiscard,
  });

  final SessionSummaryTotals summary;
  final UnitsPreference units;
  final bool isSaving;
  final VoidCallback onSave;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canSave = summary.setsCompleted > 0 && !isSaving;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Workout summary',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          VitaCard(
            child: Column(
              children: [
                _SummaryRow(
                  label: 'Total time',
                  value: WorkoutSessionCalculator.formatMmSs(summary.elapsedSec),
                ),
                const Divider(height: 16),
                _SummaryRow(
                  label: 'Sets completed',
                  value: '${summary.setsCompleted}',
                ),
                const Divider(height: 16),
                _SummaryRow(
                  label: 'Total volume',
                  value: UnitsFormatter.formatWeight(
                    summary.totalVolumeKg,
                    units.weightUnit,
                  ),
                ),
                if (summary.totalDistanceKm > 0) ...[
                  const Divider(height: 16),
                  _SummaryRow(
                    label: 'Distance',
                    value: UnitsFormatter.formatDistanceDecimal(
                      summary.totalDistanceKm,
                      units.distanceUnit,
                    ),
                  ),
                ],
                const Divider(height: 16),
                _SummaryRow(
                  label: 'Personal bests',
                  value: '${summary.prCount} PR${summary.prCount == 1 ? '' : 's'}',
                ),
                if (summary.estimatedCalories != null) ...[
                  const Divider(height: 16),
                  _SummaryRow(
                    label: 'Calories burned (Estimate)',
                    value: '~${summary.estimatedCalories} kcal',
                  ),
                ],
              ],
            ),
          ),
          if (summary.setsCompleted == 0) ...[
            const SizedBox(height: 12),
            Text(
              'Complete at least one set before saving.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.error,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
          VitaButton(
            label: 'Save workout',
            icon: Icons.check_outlined,
            isLoading: isSaving,
            onPressed: canSave ? onSave : null,
          ),
          const SizedBox(height: 12),
          VitaButton(
            label: 'Discard',
            variant: VitaButtonVariant.destructive,
            onPressed: isSaving ? null : onDiscard,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
