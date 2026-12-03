import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_empty_state.dart';
import '../../core/widgets/vita_error_view.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../data/local/app_database.dart';
import '../../domain/entities/mood_level.dart';
import '../dashboard/widgets/dashboard_skeleton.dart';
import 'mood_view_model.dart';

/// Mood Journal screen for daily emotional and energy check-ins.
class MoodScreen extends ConsumerStatefulWidget {
  const MoodScreen({super.key});

  @override
  ConsumerState<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends ConsumerState<MoodScreen> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _syncNoteController(String note) {
    if (_noteController.text != note) {
      _noteController.value = TextEditingValue(
        text: note,
        selection: TextSelection.collapsed(offset: note.length),
      );
    }
  }

  Future<bool> _confirmDiscard(BuildContext context) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        content: const Text(
          'You have unsaved mood journal edits. Leave without saving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Discard',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete mood entry?'),
        content: const Text('This removes the entry from your journal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _pickDate(
    BuildContext context,
    DateTime current,
    List<MoodEntry> entries,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !mounted) return;
    ref.read(moodFormProvider.notifier).selectDate(picked, entries);
  }

  Future<void> _onSave(BuildContext context) async {
    HapticFeedback.lightImpact();
    final wasEditing = ref.read(moodFormProvider).isEditing;
    final result = await ref.read(moodFormProvider.notifier).save();
    if (!context.mounted || result == null) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                wasEditing ? 'Mood entry updated' : 'Mood entry saved',
              ),
            ),
          );
      },
      failure: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  Future<void> _onDelete(BuildContext context, String entryId) async {
    final confirmed = await _confirmDelete(context);
    if (!confirmed || !context.mounted) return;

    final notifier = ref.read(moodFormProvider.notifier);
    final result = await notifier.deleteEntry(entryId);
    if (!context.mounted || result == null) return;

    result.when(
      success: (_) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Mood entry deleted'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => notifier.restoreEntry(entryId),
              ),
            ),
          );
      },
      failure: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(moodEntriesStreamProvider);
    final form = ref.watch(moodFormProvider);

    ref.listen<MoodFormState>(moodFormProvider, (_, next) {
      _syncNoteController(next.note);
    });

    return PopScope(
      canPop: !form.isDirty || form.isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard(context);
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Mood Journal'),
        ),
        body: entriesAsync.when(
          loading: () => const DashboardSkeleton(),
          error: (error, _) => VitaErrorView(
            message: error.toString(),
            onRetry: () => ref.invalidate(moodEntriesStreamProvider),
          ),
          data: (entries) {
            final now = DateTime.now();
            final recent = MoodViewModel.filterRecent30Days(entries, now: now);
            final averages = MoodViewModel.calculate7DayAverages(
              entries,
              now: now,
            );

            return SafeArea(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(AppConstants.pagePadding),
                children: [
                  _MoodEntryCard(
                    form: form,
                    noteController: _noteController,
                    onPickDate: () =>
                        _pickDate(context, form.selectedDate, entries),
                    onSelectMood: (m) =>
                        ref.read(moodFormProvider.notifier).selectMood(m),
                    onEnergyChanged: (e) =>
                        ref.read(moodFormProvider.notifier).setEnergy(e),
                    onNoteChanged: (n) =>
                        ref.read(moodFormProvider.notifier).setNote(n),
                    onSave: () => _onSave(context),
                    onDelete: form.loadedEntryId == null
                        ? null
                        : () => _onDelete(context, form.loadedEntryId!),
                  ),
                  const SizedBox(height: 20),
                  _RecentEntriesSection(
                    recent: recent,
                    averages: averages,
                    onTapEntry: (entry) =>
                        ref.read(moodFormProvider.notifier).loadEntry(entry),
                    onDeleteEntry: (entry) => _onDelete(context, entry.id),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MoodEntryCard extends StatelessWidget {
  const _MoodEntryCard({
    required this.form,
    required this.noteController,
    required this.onPickDate,
    required this.onSelectMood,
    required this.onEnergyChanged,
    required this.onNoteChanged,
    required this.onSave,
    required this.onDelete,
  });

  final MoodFormState form;
  final TextEditingController noteController;
  final VoidCallback onPickDate;
  final ValueChanged<int> onSelectMood;
  final ValueChanged<int> onEnergyChanged;
  final ValueChanged<String> onNoteChanged;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateLabel = MoodViewModel.formatRelativeDate(form.selectedDate);

    return VitaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How do you feel today?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onPickDate,
            borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppConstants.minTouchTarget,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      dateLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Change date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: MoodLevel.values.map((level) {
              final selected = form.selectedMood == level.value;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  excludeSemantics: true,
                  label:
                      'Mood ${level.label}, ${selected ? 'selected' : 'not selected'}',
                  child: InkWell(
                    onTap: () => onSelectMood(level.value),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: AppConstants.minTouchTarget,
                            height: AppConstants.minTouchTarget,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? colors.primaryContainer
                                  : Colors.transparent,
                              border: Border.all(
                                color: selected
                                    ? colors.primary
                                    : colors.outline,
                                width: selected ? 2 : 1.2,
                              ),
                            ),
                            child: Icon(
                              level.icon,
                              color: selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            level.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (form.moodError != null) ...[
            const SizedBox(height: 8),
            Text(
              form.moodError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Energy level',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Energy: ${form.energy} of 5',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: form.energy.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '${form.energy}',
            onChanged: (v) => onEnergyChanged(v.round()),
          ),
          const SizedBox(height: 8),
          VitaTextField(
            controller: noteController,
            label: 'Notes (optional)',
            hintText: 'Anything affecting your mood or energy today?',
            maxLines: 3,
            maxLength: 300,
            onChanged: onNoteChanged,
          ),
          const SizedBox(height: 16),
          VitaButton(
            label: form.isEditing ? 'Update entry' : 'Save entry',
            isLoading: form.isSaving,
            onPressed: form.isSaving ? null : onSave,
          ),
          if (form.isEditing && onDelete != null) ...[
            const SizedBox(height: 10),
            VitaButton(
              label: 'Delete entry',
              variant: VitaButtonVariant.outlined,
              isLoading: false,
              onPressed: form.isSaving ? null : onDelete,
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentEntriesSection extends StatelessWidget {
  const _RecentEntriesSection({
    required this.recent,
    required this.averages,
    required this.onTapEntry,
    required this.onDeleteEntry,
  });

  final List<MoodEntry> recent;
  final MoodAverages averages;
  final ValueChanged<MoodEntry> onTapEntry;
  final ValueChanged<MoodEntry> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent entries',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (averages.hasData) ...[
          const SizedBox(height: 4),
          Text(
            '7-day average: Mood ${averages.avgMood.toStringAsFixed(1)} · Energy ${averages.avgEnergy.toStringAsFixed(1)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (recent.isEmpty)
          const VitaEmptyState(
            icon: Icons.mood_outlined,
            title: 'No entries yet. Log how you feel today.',
            message: '',
          )
        else
          ...recent.map((entry) {
            final level = MoodLevel.fromValue(entry.mood);
            final relativeDate = MoodViewModel.formatRelativeDate(
              entry.loggedAt,
            );
            final note = entry.note?.trim() ?? '';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VitaCard(
                onTap: () => onTapEntry(entry),
                semanticLabel:
                    '${level.label}, energy ${entry.energy}, $relativeDate',
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.primary,
                      child: Icon(level.icon),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${level.label}, energy ${entry.energy}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (note.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            relativeDate,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit entry',
                      onPressed: () => onTapEntry(entry),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete entry',
                      onPressed: () => onDeleteEntry(entry),
                      icon: Icon(Icons.delete_outline, color: colors.error),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
