import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/units_formatter.dart';
import '../../domain/goal_calculator.dart';
import '../../providers/app_providers.dart';
import '../profile/profile_view_model.dart';

/// Immutable state for the 4-step DailyVita onboarding & goal recalculation flow.
class OnboardingState {
  const OnboardingState({
    this.step = 0,
    this.sex = UserSex.male,
    this.birthYearText = '1998',
    this.heightCmText = '170',
    this.weightText = '70',
    this.activityLevel = ActivityLevel.moderate,
    this.goalType = GoalType.maintain,
    this.calorieGoalText = '2200',
    this.proteinGoalText = '112',
    this.carbsGoalText = '275',
    this.fatGoalText = '61',
    this.waterGoalText = '10',
    this.sleepGoalText = '8',
    this.bmi = 24.2,
    this.bmiCategory = 'Normal',
    this.isSaving = false,
    this.initializedFromProfile = false,
  });

  final int step;
  final UserSex sex;
  final String birthYearText;
  final String heightCmText;
  final String weightText;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final String calorieGoalText;
  final String proteinGoalText;
  final String carbsGoalText;
  final String fatGoalText;
  final String waterGoalText;
  final String sleepGoalText;
  final double bmi;
  final String bmiCategory;
  final bool isSaving;
  final bool initializedFromProfile;

  OnboardingState copyWith({
    int? step,
    UserSex? sex,
    String? birthYearText,
    String? heightCmText,
    String? weightText,
    ActivityLevel? activityLevel,
    GoalType? goalType,
    String? calorieGoalText,
    String? proteinGoalText,
    String? carbsGoalText,
    String? fatGoalText,
    String? waterGoalText,
    String? sleepGoalText,
    double? bmi,
    String? bmiCategory,
    bool? isSaving,
    bool? initializedFromProfile,
  }) {
    return OnboardingState(
      step: step ?? this.step,
      sex: sex ?? this.sex,
      birthYearText: birthYearText ?? this.birthYearText,
      heightCmText: heightCmText ?? this.heightCmText,
      weightText: weightText ?? this.weightText,
      activityLevel: activityLevel ?? this.activityLevel,
      goalType: goalType ?? this.goalType,
      calorieGoalText: calorieGoalText ?? this.calorieGoalText,
      proteinGoalText: proteinGoalText ?? this.proteinGoalText,
      carbsGoalText: carbsGoalText ?? this.carbsGoalText,
      fatGoalText: fatGoalText ?? this.fatGoalText,
      waterGoalText: waterGoalText ?? this.waterGoalText,
      sleepGoalText: sleepGoalText ?? this.sleepGoalText,
      bmi: bmi ?? this.bmi,
      bmiCategory: bmiCategory ?? this.bmiCategory,
      isSaving: isSaving ?? this.isSaving,
      initializedFromProfile:
          initializedFromProfile ?? this.initializedFromProfile,
    );
  }
}

class OnboardingNotifier extends Notifier<OnboardingState> {
  @override
  OnboardingState build() {
    final existing = ref.read(profileGoalsProvider).value;
    final weightUnit = ref.read(unitsProvider).weightUnit;
    if (existing != null) {
      final weightKg = existing.bodyWeightKg ?? 70.0;
      final displayWeight = UnitsFormatter.kgToDisplay(weightKg, weightUnit);
      final weightStr = displayWeight == displayWeight.roundToDouble()
          ? '${displayWeight.toInt()}'
          : displayWeight.toStringAsFixed(1);
      final heightCm = existing.heightCm ?? 170.0;
      final heightStr = heightCm == heightCm.roundToDouble()
          ? '${heightCm.toInt()}'
          : heightCm.toStringAsFixed(1);
      final birthYear = existing.birthYear ?? 1998;
      final sex = existing.sex ?? UserSex.male;
      final activity = existing.activityLevel ?? ActivityLevel.moderate;
      final goalType = existing.goalType ?? GoalType.maintain;

      final calc = GoalCalculator.calculate(
        sex: sex,
        birthYear: birthYear,
        heightCm: heightCm,
        weightKg: weightKg,
        activityLevel: activity,
        goalType: goalType,
      );

      return OnboardingState(
        sex: sex,
        birthYearText: '$birthYear',
        heightCmText: heightStr,
        weightText: weightStr,
        activityLevel: activity,
        goalType: goalType,
        calorieGoalText: '${calc.calorieGoal}',
        proteinGoalText: '${calc.proteinGoalG}',
        carbsGoalText: '${calc.carbsGoalG}',
        fatGoalText: '${calc.fatGoalG}',
        waterGoalText: '${calc.waterGoal}',
        sleepGoalText: calc.sleepGoal == calc.sleepGoal.roundToDouble()
            ? '${calc.sleepGoal.toInt()}'
            : calc.sleepGoal.toStringAsFixed(1),
        bmi: calc.bmi,
        bmiCategory: calc.bmiCategory,
        initializedFromProfile: true,
      );
    }
    return const OnboardingState();
  }

  void setStep(int step) => state = state.copyWith(step: step);
  void setSex(UserSex sex) => state = state.copyWith(sex: sex);
  void setBirthYearText(String v) => state = state.copyWith(birthYearText: v);
  void setHeightCmText(String v) => state = state.copyWith(heightCmText: v);
  void setWeightText(String v) => state = state.copyWith(weightText: v);
  void setActivityLevel(ActivityLevel level) =>
      state = state.copyWith(activityLevel: level);
  void setGoalType(GoalType type) => state = state.copyWith(goalType: type);
  void setCalorieGoalText(String v) =>
      state = state.copyWith(calorieGoalText: v);
  void setProteinGoalText(String v) =>
      state = state.copyWith(proteinGoalText: v);
  void setCarbsGoalText(String v) => state = state.copyWith(carbsGoalText: v);
  void setFatGoalText(String v) => state = state.copyWith(fatGoalText: v);
  void setWaterGoalText(String v) => state = state.copyWith(waterGoalText: v);
  void setSleepGoalText(String v) => state = state.copyWith(sleepGoalText: v);

  double _parsedWeightKg(WeightUnit unit) {
    final raw = double.tryParse(state.weightText.trim()) ?? 70.0;
    return UnitsFormatter.displayToKg(raw, unit);
  }

  void recalculatePlan() {
    final unit = ref.read(unitsProvider).weightUnit;
    final birthYear = int.tryParse(state.birthYearText.trim()) ?? 1998;
    final heightCm = double.tryParse(state.heightCmText.trim()) ?? 170.0;
    final weightKg = _parsedWeightKg(unit);

    final calc = GoalCalculator.calculate(
      sex: state.sex,
      birthYear: birthYear,
      heightCm: heightCm,
      weightKg: weightKg,
      activityLevel: state.activityLevel,
      goalType: state.goalType,
    );

    state = state.copyWith(
      calorieGoalText: '${calc.calorieGoal}',
      proteinGoalText: '${calc.proteinGoalG}',
      carbsGoalText: '${calc.carbsGoalG}',
      fatGoalText: '${calc.fatGoalG}',
      waterGoalText: '${calc.waterGoal}',
      sleepGoalText: '${calc.sleepGoal.toInt()}',
      bmi: calc.bmi,
      bmiCategory: calc.bmiCategory,
    );
  }

  Future<Result<void>> completeOnboarding() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(AuthException('Please sign in first.'));
    }
    state = state.copyWith(isSaving: true);

    final unit = ref.read(unitsProvider).weightUnit;
    final existing = ref.read(profileGoalsProvider).value;
    final birthYear = int.tryParse(state.birthYearText.trim()) ?? 1998;
    final heightCm = double.tryParse(state.heightCmText.trim()) ?? 170.0;
    final weightKg = _parsedWeightKg(unit);
    final calorieGoal = int.tryParse(state.calorieGoalText.trim()) ?? 2000;
    final proteinGoalG = int.tryParse(state.proteinGoalText.trim()) ?? 120;
    final carbsGoalG = int.tryParse(state.carbsGoalText.trim()) ?? 220;
    final fatGoalG = int.tryParse(state.fatGoalText.trim()) ?? 60;
    final waterGoal = int.tryParse(state.waterGoalText.trim()) ?? 8;
    final sleepGoal = double.tryParse(state.sleepGoalText.trim()) ?? 8.0;

    final goalsResult = await ref.read(goalsRepositoryProvider).saveGoals(
          userId: userId,
          existing: existing,
          calorieGoal: calorieGoal,
          waterGoal: waterGoal,
          sleepGoal: sleepGoal,
          bodyWeightKg: weightKg,
          updateBodyWeight: true,
          proteinGoalG: proteinGoalG,
          carbsGoalG: carbsGoalG,
          fatGoalG: fatGoalG,
          sex: state.sex,
          birthYear: birthYear,
          heightCm: heightCm,
          activityLevel: state.activityLevel,
          goalType: state.goalType,
          onboardingDone: true,
        );

    if (goalsResult.isFailure) {
      state = state.copyWith(isSaving: false);
      return Failure(goalsResult.errorOrNull!);
    }

    final weightResult = await ref.read(bodyMetricsRepositoryProvider).logWeight(
          userId: userId,
          weightKg: weightKg,
          loggedAt: DateTime.now(),
        );

    state = state.copyWith(isSaving: false);
    if (weightResult.isFailure) {
      return Failure(weightResult.errorOrNull!);
    }
    return const Success(null);
  }

  Future<Result<void>> skipOnboarding() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(AuthException('Please sign in first.'));
    }
    state = state.copyWith(isSaving: true);
    final existing = ref.read(profileGoalsProvider).value;
    final calorieGoal = existing?.calorieGoal ?? 2000;
    final defaults = GoalCalculator.defaultMacrosForCalories(calorieGoal);

    final result = await ref.read(goalsRepositoryProvider).saveGoals(
          userId: userId,
          existing: existing,
          calorieGoal: calorieGoal,
          waterGoal: existing?.waterGoal ?? 8,
          sleepGoal: existing?.sleepGoal ?? 8.0,
          proteinGoalG: existing?.proteinGoalG ?? defaults.proteinG,
          carbsGoalG: existing?.carbsGoalG ?? defaults.carbsG,
          fatGoalG: existing?.fatGoalG ?? defaults.fatG,
          onboardingDone: true,
        );

    state = state.copyWith(isSaving: false);
    return result.when(
      success: (_) => const Success(null),
      failure: Failure.new,
    );
  }
}

final onboardingProvider =
    NotifierProvider.autoDispose<OnboardingNotifier, OnboardingState>(
  OnboardingNotifier.new,
);
