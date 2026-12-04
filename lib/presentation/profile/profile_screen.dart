import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/units_formatter.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_sync_chip.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../providers/app_providers.dart';
import 'profile_view_model.dart';

/// Profile & Settings screen for account, daily goals, preferences, sync, and logout.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isSyncing = false;
  bool _isLoggingOut = false;

  Future<void> _openEditNameDialog(
    BuildContext context,
    String currentName,
  ) async {
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController(text: currentName);
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit name'),
          content: Form(
            key: formKey,
            child: VitaTextField(
              label: 'Display name',
              controller: controller,
              hintText: 'Your name',
              validator: FormValidators.displayName,
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => saving = true);
                      final result = await ref
                          .read(profileActionsProvider)
                          .updateDisplayName(controller.text);
                      if (!dialogContext.mounted) return;
                      Navigator.of(dialogContext).pop();
                      if (!mounted) return;
                      result.when(
                        success: (_) => _showSnackBar('Display name updated'),
                        failure: (e) => _showSnackBar(e.message, isError: true),
                      );
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _openIntGoalSheet({
    required String title,
    required String fieldLabel,
    required int initialValue,
    required String hint,
    required String? Function(String?) validator,
    required Future<void> Function(int value) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController(text: '$initialValue');
    var submitted = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
              child: Form(
                key: formKey,
                autovalidateMode: submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    VitaTextField(
                      label: fieldLabel,
                      controller: controller,
                      hintText: hint,
                      keyboardType: TextInputType.number,
                      validator: validator,
                    ),
                    const SizedBox(height: 16),
                    VitaButton(
                      label: 'Save',
                      onPressed: () async {
                        if (!submitted) {
                          setSheetState(() => submitted = true);
                        }
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final value = int.parse(controller.text.trim());
                        await onSave(value);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _openSleepGoalSheet(ProfileState state) async {
    var hours = state.sleepGoal.clamp(4.0, 12.0);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Daily sleep goal',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  '${hours.toStringAsFixed(1)} hours',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Slider(
                  value: hours,
                  min: 4.0,
                  max: 12.0,
                  divisions: 16,
                  label: '${hours.toStringAsFixed(1)}h',
                  onChanged: (v) => setSheetState(() => hours = v),
                ),
                const SizedBox(height: 12),
                VitaButton(
                  label: 'Save',
                  onPressed: () async {
                    final error = FormValidators.sleepGoal(hours);
                    if (error != null) return;
                    final res = await ref
                        .read(profileActionsProvider)
                        .saveGoals(
                          calorieGoal: state.calorieGoal,
                          waterGoal: state.waterGoal,
                          sleepGoal: hours,
                        );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    if (!mounted) return;
                    res.when(
                      success: (_) => _showSnackBar('Sleep goal updated'),
                      failure: (e) => _showSnackBar(e.message, isError: true),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openBodyWeightSheet(ProfileState state) async {
    final unit = state.units.weightUnit;
    final formKey = GlobalKey<FormState>();
    final initialText = state.bodyWeightKg != null
        ? UnitsFormatter.formatWeight(
            state.bodyWeightKg!,
            unit,
            includeUnit: false,
          )
        : '';
    final controller = TextEditingController(text: initialText);
    var submitted = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
              child: Form(
                key: formKey,
                autovalidateMode: submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Body weight (optional)',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Used only for optional workout calorie estimates.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    VitaTextField(
                      label: 'Body weight (${unit.label})',
                      controller: controller,
                      hintText: unit == WeightUnit.kg ? '30-300' : '66-660',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final parsed = double.tryParse(v.trim());
                        if (parsed == null) return 'Enter a valid weight';
                        final kg = UnitsFormatter.displayToKg(parsed, unit);
                        if (kg < 30 || kg > 300) {
                          return 'Body weight must be between 30 and 300 kg';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    VitaButton(
                      label: 'Save',
                      onPressed: () async {
                        if (!submitted) {
                          setSheetState(() => submitted = true);
                        }
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final raw = controller.text.trim();
                        final bwKg = raw.isEmpty
                            ? null
                            : UnitsFormatter.displayToKg(
                                double.parse(raw),
                                unit,
                              );
                        final res = await ref
                            .read(profileActionsProvider)
                            .saveGoals(
                              calorieGoal: state.calorieGoal,
                              waterGoal: state.waterGoal,
                              sleepGoal: state.sleepGoal,
                              bodyWeightKg: bwKg,
                              updateBodyWeight: true,
                            );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                        if (!mounted) return;
                        res.when(
                          success: (_) => _showSnackBar('Body weight updated'),
                          failure: (e) =>
                              _showSnackBar(e.message, isError: true),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _onToggleReminders(bool enabled) async {
    final ok = await ref
        .read(profileActionsProvider)
        .toggleMasterReminders(enabled);
    if (!mounted || ok) return;
    _showSnackBar(
      'Notification permission denied. Enable notifications for DailyVita in system settings.',
      isError: true,
    );
  }

  Future<void> _pickReminderTime({
    required ReminderTime initial,
    required ValueChanged<ReminderTime> onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked == null) return;
    onPicked(ReminderTime(hour: picked.hour, minute: picked.minute));
  }

  Future<void> _onSyncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final result = await ref.read(profileActionsProvider).syncNow();
    if (!mounted) return;
    setState(() => _isSyncing = false);
    result.when(
      success: (_) => _showSnackBar('Everything is up to date'),
      failure: (e) => _showSnackBar(e.message, isError: true),
    );
  }

  Future<void> _onLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'Syncing and reminders will stop. Your local data stays safely on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Log out',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    final result = await ref.read(profileActionsProvider).logout();
    if (!mounted) return;
    setState(() => _isLoggingOut = false);
    result.when(
      success: (_) {},
      failure: (e) => _showSnackBar(e.message, isError: true),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  String _formatWeightChange(ProfileState state) {
    if (state.weightEntryCount == 0) {
      return 'Log your weight to track progress over time.';
    }
    if (state.weightEntryCount == 1 || state.weightDeltaKg == null) {
      return 'First weight entry recorded.';
    }
    final delta = state.weightDeltaKg!;
    if (delta == 0) {
      return 'No change since first entry';
    }
    final absFormatted = UnitsFormatter.formatWeight(
      delta.abs(),
      state.units.weightUnit,
    );
    final sign = delta > 0 ? '+' : '-';
    return '$sign$absFormatted since first entry';
  }

  Future<void> _openLogWeightSheet(ProfileState state) async {
    final formKey = GlobalKey<FormState>();
    final unit = state.units.weightUnit;
    final initialDisplay = state.bodyWeightKg != null
        ? UnitsFormatter.kgToDisplay(state.bodyWeightKg!, unit)
        : null;
    final controller = TextEditingController(
      text: initialDisplay == null
          ? ''
          : (initialDisplay == initialDisplay.roundToDouble()
                ? '${initialDisplay.toInt()}'
                : initialDisplay.toStringAsFixed(1)),
    );
    var selectedDate = DateTime.now();
    var submitted = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          final dateLabel = DateFormat('EEE, d MMM yyyy').format(selectedDate);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppConstants.pagePadding,
                16,
                AppConstants.pagePadding,
                16 + bottomInset,
              ),
              child: Form(
                key: formKey,
                autovalidateMode: submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Log weight',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    VitaTextField(
                      label: 'Weight (${unit.label})',
                      controller: controller,
                      hintText: unit == WeightUnit.kg
                          ? 'e.g. 70.5'
                          : 'e.g. 155',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) =>
                          FormValidators.requiredBodyWeight(v, unit),
                    ),
                    const SizedBox(height: 12),
                    VitaCard(
                      onTap: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate.isAfter(now)
                              ? now
                              : selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: now,
                        );
                        if (picked != null) {
                          setSheetState(() => selectedDate = picked);
                        }
                      },
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(dateLabel)),
                          const Icon(Icons.edit_outlined, size: 18),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    VitaButton(
                      label: 'Save weight',
                      onPressed: () async {
                        if (!submitted) {
                          setSheetState(() => submitted = true);
                        }
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final parsed = double.parse(controller.text.trim());
                        final kg = UnitsFormatter.displayToKg(parsed, unit);
                        final res = await ref
                            .read(profileActionsProvider)
                            .logWeight(weightKg: kg, loggedAt: selectedDate);
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        if (!mounted) return;
                        res.when(
                          success: (_) => _showSnackBar('Weight logged'),
                          failure: (e) =>
                              _showSnackBar(e.message, isError: true),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    controller.dispose();
  }

  String _formatTimeOfDay(BuildContext context, ReminderTime time) {
    return MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay(hour: time.hour, minute: time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(profileStateProvider);
    final actions = ref.read(profileActionsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Profile and Settings'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primaryContainer,
                          border: Border.all(color: colors.primary, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          state.initial,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (state.email.isNotEmpty)
                              Text(
                                state.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () =>
                          _openEditNameDialog(context, state.displayName),
                      child: const Text('Edit name'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Daily goals',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            VitaCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _GoalRow(
                    icon: Icons.local_fire_department_outlined,
                    label: 'Calories',
                    value: '${state.calorieGoal} kcal',
                    onTap: () => _openIntGoalSheet(
                      title: 'Daily calorie goal',
                      fieldLabel: 'Calories (kcal)',
                      initialValue: state.calorieGoal,
                      hint: '800-6000',
                      validator: FormValidators.calorieGoal,
                      onSave: (v) async {
                        final res = await actions.saveGoals(
                          calorieGoal: v,
                          waterGoal: state.waterGoal,
                          sleepGoal: state.sleepGoal,
                        );
                        if (!mounted) return;
                        res.when(
                          success: (_) => _showSnackBar('Calorie goal updated'),
                          failure: (e) =>
                              _showSnackBar(e.message, isError: true),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  _GoalRow(
                    icon: Icons.water_drop_outlined,
                    label: 'Water',
                    value: '${state.waterGoal} glasses',
                    onTap: () => _openIntGoalSheet(
                      title: 'Daily water goal',
                      fieldLabel: 'Water (glasses)',
                      initialValue: state.waterGoal,
                      hint: '1-20',
                      validator: FormValidators.waterGoal,
                      onSave: (v) async {
                        final res = await actions.saveGoals(
                          calorieGoal: state.calorieGoal,
                          waterGoal: v,
                          sleepGoal: state.sleepGoal,
                        );
                        if (!mounted) return;
                        res.when(
                          success: (_) => _showSnackBar('Water goal updated'),
                          failure: (e) =>
                              _showSnackBar(e.message, isError: true),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  _GoalRow(
                    icon: Icons.bedtime_outlined,
                    label: 'Sleep',
                    value: '${state.sleepGoal.toStringAsFixed(1)} hours',
                    onTap: () => _openSleepGoalSheet(state),
                  ),
                  const Divider(height: 1),
                  _GoalRow(
                    icon: Icons.monitor_weight_outlined,
                    label: 'Body weight',
                    value: state.bodyWeightKg == null
                        ? 'Not set'
                        : UnitsFormatter.formatWeight(
                            state.bodyWeightKg!,
                            state.units.weightUnit,
                          ),
                    onTap: () => _openBodyWeightSheet(state),
                  ),
                  const Divider(height: 1),
                  _GoalRow(
                    icon: Icons.calculate_outlined,
                    label: 'Smart goals',
                    value: 'Recalculate my goals',
                    onTap: () => context.push('/onboarding', extra: true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Body',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current weight',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.bodyWeightKg == null
                                ? 'Not logged'
                                : UnitsFormatter.formatWeight(
                                    state.bodyWeightKg!,
                                    state.units.weightUnit,
                                  ),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      if (state.bmi != null && state.bmiCategory != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'BMI ${state.bmi!.toStringAsFixed(1)} • ${state.bmiCategory}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatWeightChange(state),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  VitaButton(
                    label: 'Log weight',
                    icon: Icons.add_outlined,
                    variant: VitaButtonVariant.outlined,
                    onPressed: () => _openLogWeightSheet(state),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Preferences',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    toggled: state.reminders.masterEnabled,
                    label:
                        'Reminders, ${state.reminders.masterEnabled ? 'on' : 'off'}',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Reminders'),
                      subtitle: const Text(
                        'Daily water, workout, and meal nudges',
                      ),
                      value: state.reminders.masterEnabled,
                      onChanged: _onToggleReminders,
                    ),
                  ),
                  if (state.reminders.masterEnabled) ...[
                    const Divider(height: 8),
                    Semantics(
                      toggled: state.reminders.waterEnabled,
                      label:
                          'Water reminder, ${state.reminders.waterEnabled ? 'on' : 'off'}',
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Water reminder'),
                        subtitle: const Text('10:00, 14:00, 18:00'),
                        value: state.reminders.waterEnabled,
                        onChanged: (v) => actions.updateReminderSettings(
                          state.reminders.copyWith(waterEnabled: v),
                        ),
                      ),
                    ),
                    _ReminderTimeRow(
                      title: 'Workout reminder',
                      timeText: _formatTimeOfDay(
                        context,
                        state.reminders.workoutTime,
                      ),
                      enabled: state.reminders.workoutEnabled,
                      onToggle: (v) => actions.updateReminderSettings(
                        state.reminders.copyWith(workoutEnabled: v),
                      ),
                      onPickTime: () => _pickReminderTime(
                        initial: state.reminders.workoutTime,
                        onPicked: (t) => actions.updateReminderSettings(
                          state.reminders.copyWith(workoutTime: t),
                        ),
                      ),
                    ),
                    _ReminderTimeRow(
                      title: 'Log meals reminder',
                      timeText: _formatTimeOfDay(
                        context,
                        state.reminders.mealsTime,
                      ),
                      enabled: state.reminders.mealsEnabled,
                      onToggle: (v) => actions.updateReminderSettings(
                        state.reminders.copyWith(mealsEnabled: v),
                      ),
                      onPickTime: () => _pickReminderTime(
                        initial: state.reminders.mealsTime,
                        onPicked: (t) => actions.updateReminderSettings(
                          state.reminders.copyWith(mealsTime: t),
                        ),
                      ),
                    ),
                  ],
                  const Divider(height: 16),
                  Text(
                    'Dark mode',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('System'),
                          ),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Light'),
                          ),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Dark'),
                          ),
                        ),
                      ],
                      selected: {state.themeMode},
                      onSelectionChanged: (selected) =>
                          actions.setThemeMode(selected.first),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Units',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<WeightUnit>(
                        segments: const [
                          ButtonSegment(
                            value: WeightUnit.kg,
                            label: Text('kg'),
                          ),
                          ButtonSegment(
                            value: WeightUnit.lb,
                            label: Text('lb'),
                          ),
                        ],
                        selected: {state.units.weightUnit},
                        onSelectionChanged: (s) =>
                            actions.setWeightUnit(s.first),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<DistanceUnit>(
                        segments: const [
                          ButtonSegment(
                            value: DistanceUnit.km,
                            label: Text('km'),
                          ),
                          ButtonSegment(
                            value: DistanceUnit.mi,
                            label: Text('mi'),
                          ),
                        ],
                        selected: {state.units.distanceUnit},
                        onSelectionChanged: (s) =>
                            actions.setDistanceUnit(s.first),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sync',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const VitaSyncChip(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Last synced: ${ProfileActions.formatLastSynced(state.syncState.lastSyncedAt)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${state.syncState.pendingCount} pending changes'
                    '${state.syncState.failedCount > 0 ? ' • ${state.syncState.failedCount} failed' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: state.syncState.failedCount > 0
                          ? colors.error
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  if (state.syncState.lastError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      state.syncState.lastError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  VitaButton(
                    label: 'Sync now',
                    icon: Icons.sync,
                    isLoading: _isSyncing,
                    onPressed: _isSyncing ? null : _onSyncNow,
                  ),
                  if (state.syncState.failedCount > 0) ...[
                    const SizedBox(height: 8),
                    VitaButton(
                      label: 'Retry failed items',
                      icon: Icons.refresh_outlined,
                      variant: VitaButtonVariant.outlined,
                      isLoading: _isSyncing,
                      onPressed: _isSyncing
                          ? null
                          : () => ref
                                .read(syncServiceProvider)
                                .retryFailedItems(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isLoggingOut ? null : _onLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.error,
                side: BorderSide(color: colors.error, width: 1.5),
                minimumSize: const Size(
                  double.infinity,
                  AppConstants.minTouchTarget,
                ),
              ),
              icon: _isLoggingOut
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.error,
                      ),
                    )
                  : const Icon(Icons.logout_outlined),
              label: const Text('Log out'),
            ),
            const SizedBox(height: 20),
            Center(
              child: Column(
                children: [
                  Text(
                    '${AppConstants.appName} v${AppConstants.appVersion}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppConstants.tagline,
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
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      button: true,
      label: '$label goal, $value',
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppConstants.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: colors.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReminderTimeRow extends StatelessWidget {
  const _ReminderTimeRow({
    required this.title,
    required this.timeText,
    required this.enabled,
    required this.onToggle,
    required this.onPickTime,
  });

  final String title;
  final String timeText;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: enabled,
      label: '$title, ${enabled ? 'on' : 'off'}, $timeText',
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onPickTime,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppConstants.minTouchTarget,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.bodyLarge),
                    Text(
                      timeText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Switch(value: enabled, onChanged: onToggle),
        ],
      ),
    );
  }
}
