import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/units_formatter.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_chip.dart';
import '../../core/widgets/vita_ring.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../domain/goal_calculator.dart';
import '../../providers/app_providers.dart';
import 'onboarding_view_model.dart';

/// 4-step onboarding & smart goal calculator flow (`/onboarding`).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.isRecalculate = false,
  });

  final bool isRecalculate;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  final _aboutFormKey = GlobalKey<FormState>();
  final _planFormKey = GlobalKey<FormState>();

  late final TextEditingController _birthYearController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;
  late final TextEditingController _waterController;
  late final TextEditingController _sleepController;

  bool _aboutSubmitted = false;
  bool _planSubmitted = false;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(onboardingProvider);
    _birthYearController = TextEditingController(text: initial.birthYearText);
    _heightController = TextEditingController(text: initial.heightCmText);
    _weightController = TextEditingController(text: initial.weightText);
    _caloriesController = TextEditingController(text: initial.calorieGoalText);
    _proteinController = TextEditingController(text: initial.proteinGoalText);
    _carbsController = TextEditingController(text: initial.carbsGoalText);
    _fatController = TextEditingController(text: initial.fatGoalText);
    _waterController = TextEditingController(text: initial.waterGoalText);
    _sleepController = TextEditingController(text: initial.sleepGoalText);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _birthYearController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _waterController.dispose();
    _sleepController.dispose();
    super.dispose();
  }

  void _syncPlanControllers(OnboardingState s) {
    _caloriesController.text = s.calorieGoalText;
    _proteinController.text = s.proteinGoalText;
    _carbsController.text = s.carbsGoalText;
    _fatController.text = s.fatGoalText;
    _waterController.text = s.waterGoalText;
    _sleepController.text = s.sleepGoalText;
  }

  Future<void> _goToStep(int step) async {
    ref.read(onboardingProvider.notifier).setStep(step);
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        step,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _onNext() async {
    final state = ref.read(onboardingProvider);
    final notifier = ref.read(onboardingProvider.notifier);

    if (state.step == 0) {
      await _goToStep(1);
      return;
    }

    if (state.step == 1) {
      if (!_aboutSubmitted) {
        setState(() => _aboutSubmitted = true);
      }
      if (!(_aboutFormKey.currentState?.validate() ?? false)) return;
      notifier.setBirthYearText(_birthYearController.text);
      notifier.setHeightCmText(_heightController.text);
      notifier.setWeightText(_weightController.text);
      await _goToStep(2);
      return;
    }

    if (state.step == 2) {
      notifier.recalculatePlan();
      _syncPlanControllers(ref.read(onboardingProvider));
      await _goToStep(3);
      return;
    }

    if (state.step == 3) {
      if (!_planSubmitted) {
        setState(() => _planSubmitted = true);
      }
      if (!(_planFormKey.currentState?.validate() ?? false)) return;

      notifier.setCalorieGoalText(_caloriesController.text);
      notifier.setProteinGoalText(_proteinController.text);
      notifier.setCarbsGoalText(_carbsController.text);
      notifier.setFatGoalText(_fatController.text);
      notifier.setWaterGoalText(_waterController.text);
      notifier.setSleepGoalText(_sleepController.text);

      final result = await notifier.completeOnboarding();
      if (!mounted) return;
      result.when(
        success: (_) {
          if (widget.isRecalculate && context.canPop()) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Goals updated')),
            );
            context.pop();
          } else {
            context.go('/home');
          }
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
  }

  Future<void> _onBack() async {
    final step = ref.read(onboardingProvider).step;
    if (step > 0) {
      await _goToStep(step - 1);
    } else if (widget.isRecalculate && context.canPop()) {
      context.pop();
    }
  }

  Future<void> _onSkip() async {
    if (widget.isRecalculate && context.canPop()) {
      context.pop();
      return;
    }
    final result = await ref.read(onboardingProvider.notifier).skipOnboarding();
    if (!mounted) return;
    result.when(
      success: (_) => context.go('/home'),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(onboardingProvider);
    final weightUnit = ref.watch(unitsProvider).weightUnit;

    return Scaffold(
      appBar: AppBar(
        leading: (state.step > 0 || widget.isRecalculate)
            ? IconButton(
                tooltip: 'Back',
                onPressed: state.isSaving ? null : _onBack,
                icon: const Icon(Icons.arrow_back_outlined),
              )
            : null,
        title: Text('Step ${state.step + 1} of 4'),
        actions: [
          if (state.step < 3)
            TextButton(
              onPressed: state.isSaving ? null : _onSkip,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppConstants.minTouchTarget,
                  AppConstants.minTouchTarget,
                ),
              ),
              child: const Text('Skip for now'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.pagePadding,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (state.step + 1) / 4,
                  minHeight: 6,
                  backgroundColor: colors.primaryContainer,
                  color: colors.primary,
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _WelcomeStep(
                    onGetStarted: state.isSaving ? null : _onNext,
                  ),
                  _AboutYouStep(
                    formKey: _aboutFormKey,
                    submitted: _aboutSubmitted,
                    state: state,
                    weightUnit: weightUnit,
                    birthYearController: _birthYearController,
                    heightController: _heightController,
                    weightController: _weightController,
                    onSexSelected: (sex) =>
                        ref.read(onboardingProvider.notifier).setSex(sex),
                  ),
                  _GoalAndActivityStep(
                    state: state,
                    onGoalSelected: (goal) =>
                        ref.read(onboardingProvider.notifier).setGoalType(goal),
                    onActivitySelected: (level) => ref
                        .read(onboardingProvider.notifier)
                        .setActivityLevel(level),
                  ),
                  _PlanStep(
                    formKey: _planFormKey,
                    submitted: _planSubmitted,
                    state: state,
                    caloriesController: _caloriesController,
                    proteinController: _proteinController,
                    carbsController: _carbsController,
                    fatController: _fatController,
                    waterController: _waterController,
                    sleepController: _sleepController,
                  ),
                ],
              ),
            ),
            if (state.step > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.pagePadding,
                  8,
                  AppConstants.pagePadding,
                  16,
                ),
                child: VitaButton(
                  label: state.step == 3 ? 'Start my journey' : 'Continue',
                  icon: state.step == 3
                      ? Icons.check_outlined
                      : Icons.arrow_forward_outlined,
                  isLoading: state.isSaving,
                  onPressed: state.isSaving ? null : _onNext,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({required this.onGetStarted});

  final VoidCallback? onGetStarted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.all(AppConstants.pagePadding),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            label: 'DailyVita wellness ring',
            child: const VitaRing(
              value: 0.82,
              label: 'DailyVita',
              size: 140,
              strokeWidth: 12,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Welcome to DailyVita',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'Your daily health, in one place.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 36),
          VitaButton(
            label: 'Get started',
            icon: Icons.arrow_forward_outlined,
            onPressed: onGetStarted,
          ),
        ],
      ),
    );
  }
}

class _AboutYouStep extends StatelessWidget {
  const _AboutYouStep({
    required this.formKey,
    required this.submitted,
    required this.state,
    required this.weightUnit,
    required this.birthYearController,
    required this.heightController,
    required this.weightController,
    required this.onSexSelected,
  });

  final GlobalKey<FormState> formKey;
  final bool submitted;
  final OnboardingState state;
  final WeightUnit weightUnit;
  final TextEditingController birthYearController;
  final TextEditingController heightController;
  final TextEditingController weightController;
  final ValueChanged<UserSex> onSexSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.pagePadding),
      child: Form(
        key: formKey,
        autovalidateMode: submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'About you',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Used to personalize your daily calorie, macro, and hydration targets.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Sex',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: UserSex.values
                  .map(
                    (sex) => VitaChip(
                      label: sex.label,
                      selected: state.sex == sex,
                      onSelected: (_) => onSexSelected(sex),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            VitaTextField(
              label: 'Birth year',
              controller: birthYearController,
              hintText: 'e.g. 1998',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: FormValidators.birthYear,
            ),
            const SizedBox(height: 16),
            VitaTextField(
              label: 'Height (cm)',
              controller: heightController,
              hintText: 'e.g. 170',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              validator: FormValidators.heightCm,
            ),
            const SizedBox(height: 16),
            VitaTextField(
              label: 'Current weight (${weightUnit.label})',
              controller: weightController,
              hintText: weightUnit == WeightUnit.kg ? 'e.g. 70' : 'e.g. 154',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              validator: (v) =>
                  FormValidators.requiredBodyWeight(v, weightUnit),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalAndActivityStep extends StatelessWidget {
  const _GoalAndActivityStep({
    required this.state,
    required this.onGoalSelected,
    required this.onActivitySelected,
  });

  final OnboardingState state;
  final ValueChanged<GoalType> onGoalSelected;
  final ValueChanged<ActivityLevel> onActivitySelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your goal & activity',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Primary goal',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...GoalType.values.map(
            (goal) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: VitaCard(
                onTap: () => onGoalSelected(goal),
                semanticLabel: '${goal.label}, ${goal.subtitle}',
                child: Row(
                  children: [
                    Icon(
                      state.goalType == goal
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: state.goalType == goal
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.label,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            goal.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Activity level',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...ActivityLevel.values.map(
            (level) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: VitaCard(
                onTap: () => onActivitySelected(level),
                semanticLabel: '${level.label}, ${level.subtitle}',
                child: Row(
                  children: [
                    Icon(
                      state.activityLevel == level
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: state.activityLevel == level
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            level.label,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            level.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanStep extends StatelessWidget {
  const _PlanStep({
    required this.formKey,
    required this.submitted,
    required this.state,
    required this.caloriesController,
    required this.proteinController,
    required this.carbsController,
    required this.fatController,
    required this.waterController,
    required this.sleepController,
  });

  final GlobalKey<FormState> formKey;
  final bool submitted;
  final OnboardingState state;
  final TextEditingController caloriesController;
  final TextEditingController proteinController;
  final TextEditingController carbsController;
  final TextEditingController fatController;
  final TextEditingController waterController;
  final TextEditingController sleepController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.pagePadding),
      child: Form(
        key: formKey,
        autovalidateMode: submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your plan',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            VitaCard(
              child: Row(
                children: [
                  Semantics(
                    label:
                        'Daily calorie target ${caloriesController.text} kilocalories',
                    child: VitaRing(
                      value: 0.75,
                      label: '${caloriesController.text} kcal',
                      size: 92,
                      strokeWidth: 9,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BMI ${state.bmi.toStringAsFixed(1)} (${state.bmiCategory})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Goal: ${state.goalType.label}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Estimates only, not medical advice',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            VitaTextField(
              label: 'Daily calories (kcal)',
              controller: caloriesController,
              keyboardType: TextInputType.number,
              validator: FormValidators.calorieGoal,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VitaTextField(
                    label: 'Protein (g)',
                    controller: proteinController,
                    keyboardType: TextInputType.number,
                    validator: (v) =>
                        FormValidators.macroGoalG(v, label: 'Protein'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VitaTextField(
                    label: 'Carbs (g)',
                    controller: carbsController,
                    keyboardType: TextInputType.number,
                    validator: (v) =>
                        FormValidators.macroGoalG(v, label: 'Carbs'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VitaTextField(
                    label: 'Fat (g)',
                    controller: fatController,
                    keyboardType: TextInputType.number,
                    validator: (v) =>
                        FormValidators.macroGoalG(v, label: 'Fat'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VitaTextField(
                    label: 'Water (glasses)',
                    controller: waterController,
                    keyboardType: TextInputType.number,
                    validator: FormValidators.waterGoal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VitaTextField(
                    label: 'Sleep (hours)',
                    controller: sleepController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final parsed = double.tryParse(v?.trim() ?? '');
                      if (parsed == null) return 'Enter 4 to 12 hours';
                      return FormValidators.sleepGoal(parsed);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
