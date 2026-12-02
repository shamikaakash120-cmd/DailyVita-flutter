import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../providers/app_providers.dart';

/// 7-day average mood and energy summary.
class MoodAverages {
  const MoodAverages({
    required this.avgMood,
    required this.avgEnergy,
    required this.count,
  });

  const MoodAverages.empty()
      : avgMood = 0,
        avgEnergy = 0,
        count = 0;

  final double avgMood;
  final double avgEnergy;
  final int count;

  bool get hasData => count > 0;
}

/// Immutable form state for [MoodScreen].
class MoodFormState {
  const MoodFormState({
    required this.selectedDate,
    required this.selectedMood,
    required this.energy,
    required this.note,
    required this.moodError,
    required this.isSaving,
    required this.loadedEntryId,
    required this.initialMood,
    required this.initialEnergy,
    required this.initialNote,
    required this.initializedFromStream,
  });

  factory MoodFormState.initial({DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    return MoodFormState(
      selectedDate: today,
      selectedMood: null,
      energy: 3,
      note: '',
      moodError: null,
      isSaving: false,
      loadedEntryId: null,
      initialMood: null,
      initialEnergy: 3,
      initialNote: '',
      initializedFromStream: false,
    );
  }

  final DateTime selectedDate;
  final int? selectedMood;
  final int energy;
  final String note;
  final String? moodError;
  final bool isSaving;
  final String? loadedEntryId;
  final int? initialMood;
  final int initialEnergy;
  final String initialNote;
  final bool initializedFromStream;

  bool get isEditing => loadedEntryId != null;

  bool get isDirty =>
      selectedMood != initialMood ||
      energy != initialEnergy ||
      note.trim() != initialNote.trim();

  MoodFormState copyWith({
    DateTime? selectedDate,
    int? selectedMood,
    bool clearSelectedMood = false,
    int? energy,
    String? note,
    String? moodError,
    bool clearMoodError = false,
    bool? isSaving,
    String? loadedEntryId,
    bool clearLoadedEntryId = false,
    int? initialMood,
    bool clearInitialMood = false,
    int? initialEnergy,
    String? initialNote,
    bool? initializedFromStream,
  }) {
    return MoodFormState(
      selectedDate: selectedDate ?? this.selectedDate,
      selectedMood:
          clearSelectedMood ? null : (selectedMood ?? this.selectedMood),
      energy: energy ?? this.energy,
      note: note ?? this.note,
      moodError: clearMoodError ? null : (moodError ?? this.moodError),
      isSaving: isSaving ?? this.isSaving,
      loadedEntryId:
          clearLoadedEntryId ? null : (loadedEntryId ?? this.loadedEntryId),
      initialMood:
          clearInitialMood ? null : (initialMood ?? this.initialMood),
      initialEnergy: initialEnergy ?? this.initialEnergy,
      initialNote: initialNote ?? this.initialNote,
      initializedFromStream:
          initializedFromStream ?? this.initializedFromStream,
    );
  }
}

/// Pure helpers and calculations for the Mood Journal feature.
class MoodViewModel {
  const MoodViewModel._();

  static final DateFormat _shortDateFormat = DateFormat('EEE, d MMM');

  /// Validates that a mood level (1-5) has been selected.
  static String? validateMoodSelection(int? mood) {
    if (mood == null || mood < 1 || mood > 5) {
      return 'Select how you feel';
    }
    return null;
  }

  /// Finds the single mood entry matching [day], if any.
  static MoodEntry? findEntryForDay(List<MoodEntry> entries, DateTime day) {
    for (final entry in entries) {
      if (!entry.isDeleted && AppDateUtils.isSameDay(entry.loggedAt, day)) {
        return entry;
      }
    }
    return null;
  }

  /// Returns non-deleted entries from the last 30 days, sorted newest first.
  static List<MoodEntry> filterRecent30Days(
    List<MoodEntry> entries, {
    required DateTime now,
  }) {
    final start = AppDateUtils.startOfDay(now).subtract(const Duration(days: 29));
    final end = AppDateUtils.endOfDay(now);
    final recent = entries
        .where(
          (e) =>
              !e.isDeleted &&
              !e.loggedAt.isBefore(start) &&
              !e.loggedAt.isAfter(end),
        )
        .toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    return recent;
  }

  /// Computes 7-day average mood and energy (including today).
  static MoodAverages calculate7DayAverages(
    List<MoodEntry> entries, {
    required DateTime now,
  }) {
    final start = AppDateUtils.startOfDay(now).subtract(const Duration(days: 6));
    final end = AppDateUtils.endOfDay(now);
    final window = entries.where(
      (e) =>
          !e.isDeleted &&
          !e.loggedAt.isBefore(start) &&
          !e.loggedAt.isAfter(end),
    );

    var count = 0;
    var moodSum = 0;
    var energySum = 0;
    for (final entry in window) {
      count += 1;
      moodSum += entry.mood;
      energySum += entry.energy;
    }
    if (count == 0) return const MoodAverages.empty();
    return MoodAverages(
      avgMood: moodSum / count,
      avgEnergy: energySum / count,
      count: count,
    );
  }

  /// Formats [date] relative to [now]: Today, Yesterday, or e.g. Mon, 28 Nov.
  static String formatRelativeDate(DateTime date, {DateTime? now}) {
    final ref = AppDateUtils.startOfDay(now ?? DateTime.now());
    final target = AppDateUtils.startOfDay(date);
    final diff = ref.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return _shortDateFormat.format(date);
  }
}

/// Streams all non-deleted mood entries for the signed-in user.
final StreamProvider<List<MoodEntry>> moodEntriesStreamProvider =
    StreamProvider.autoDispose<List<MoodEntry>>(
  retry: (_, _) => null,
  (ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return Stream<List<MoodEntry>>.value(const <MoodEntry>[]);
    }
    return ref.watch(moodRepositoryProvider).watchMoodEntries(userId);
  },
);

/// Manages the Mood Journal entry form and repository writes.
class MoodFormNotifier extends Notifier<MoodFormState> {
  @override
  MoodFormState build() {
    ref.listen<AsyncValue<List<MoodEntry>>>(
      moodEntriesStreamProvider,
      (_, next) {
        final entries = next.value;
        if (entries != null && !state.initializedFromStream) {
          _applyEntryForDate(state.selectedDate, entries);
        }
      },
      fireImmediately: true,
    );
    return MoodFormState.initial();
  }

  void _applyEntryForDate(DateTime date, List<MoodEntry> entries) {
    final normalized = AppDateUtils.startOfDay(date);
    final existing = MoodViewModel.findEntryForDay(entries, normalized);
    if (existing != null) {
      final noteText = existing.note ?? '';
      state = state.copyWith(
        selectedDate: normalized,
        selectedMood: existing.mood,
        energy: existing.energy,
        note: noteText,
        clearMoodError: true,
        loadedEntryId: existing.id,
        initialMood: existing.mood,
        initialEnergy: existing.energy,
        initialNote: noteText,
        initializedFromStream: true,
      );
    } else {
      state = state.copyWith(
        selectedDate: normalized,
        clearSelectedMood: true,
        energy: 3,
        note: '',
        clearMoodError: true,
        clearLoadedEntryId: true,
        clearInitialMood: true,
        initialEnergy: 3,
        initialNote: '',
        initializedFromStream: true,
      );
    }
  }

  void selectDate(DateTime date, List<MoodEntry> entries) {
    _applyEntryForDate(date, entries);
  }

  void loadEntry(MoodEntry entry) {
    final noteText = entry.note ?? '';
    state = state.copyWith(
      selectedDate: AppDateUtils.startOfDay(entry.loggedAt),
      selectedMood: entry.mood,
      energy: entry.energy,
      note: noteText,
      clearMoodError: true,
      loadedEntryId: entry.id,
      initialMood: entry.mood,
      initialEnergy: entry.energy,
      initialNote: noteText,
      initializedFromStream: true,
    );
  }

  void selectMood(int mood) {
    state = state.copyWith(
      selectedMood: mood,
      clearMoodError: true,
    );
  }

  void setEnergy(int energy) {
    state = state.copyWith(energy: energy.clamp(1, 5));
  }

  void setNote(String note) {
    state = state.copyWith(note: note);
  }

  Future<Result<String>?> save() async {
    final error = MoodViewModel.validateMoodSelection(state.selectedMood);
    if (error != null) {
      state = state.copyWith(moodError: error);
      return null;
    }

    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return null;

    state = state.copyWith(isSaving: true, clearMoodError: true);
    final result = await ref.read(moodRepositoryProvider).saveMoodForDay(
          userId: userId,
          mood: state.selectedMood!,
          energy: state.energy,
          note: state.note,
          date: state.selectedDate,
        );

    result.when(
      success: (id) {
        final trimmed = state.note.trim();
        state = state.copyWith(
          isSaving: false,
          loadedEntryId: id,
          initialMood: state.selectedMood,
          initialEnergy: state.energy,
          initialNote: trimmed,
          note: trimmed,
        );
      },
      failure: (_) {
        state = state.copyWith(isSaving: false);
      },
    );
    return result;
  }

  Future<Result<void>?> deleteEntry(String entryId) async {
    state = state.copyWith(isSaving: true);
    final result = await ref.read(moodRepositoryProvider).deleteMoodEntry(entryId);
    result.when(
      success: (_) {
        if (state.loadedEntryId == entryId) {
          state = state.copyWith(
            isSaving: false,
            clearSelectedMood: true,
            energy: 3,
            note: '',
            clearMoodError: true,
            clearLoadedEntryId: true,
            clearInitialMood: true,
            initialEnergy: 3,
            initialNote: '',
          );
        } else {
          state = state.copyWith(isSaving: false);
        }
      },
      failure: (_) {
        state = state.copyWith(isSaving: false);
      },
    );
    return result;
  }

  Future<Result<void>> restoreEntry(String entryId) {
    return ref.read(moodRepositoryProvider).restoreMoodEntry(entryId);
  }
}

final moodFormProvider =
    NotifierProvider.autoDispose<MoodFormNotifier, MoodFormState>(
  MoodFormNotifier.new,
);
