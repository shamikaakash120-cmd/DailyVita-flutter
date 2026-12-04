import 'package:shared_preferences/shared_preferences.dart';

/// Milestone events that trigger a lightweight celebration effect.
enum CelebrationEvent {
  wellnessScore80,
  waterGoalMet,
  newBadge,
  newPr,
}

/// Persists once-per-day celebration guards in [SharedPreferences] so each
/// [CelebrationEvent] is shown at most once per calendar day.
class CelebrationService {
  CelebrationService(
    this._prefs, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final SharedPreferences? _prefs;
  final DateTime Function() _clock;
  final Set<String> _memoryKeys = <String>{};

  static String _dayKey(CelebrationEvent event, DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return 'dailyvita_celebrated_${event.name}_$y-$m-$d';
  }

  /// Returns `true` if [event] has not yet been celebrated today.
  bool shouldCelebrate(CelebrationEvent event, {DateTime? now}) {
    final key = _dayKey(event, now ?? _clock());
    if (_memoryKeys.contains(key)) return false;
    return !(_prefs?.getBool(key) ?? false);
  }

  /// Marks [event] as celebrated today.
  Future<void> markCelebrated(CelebrationEvent event, {DateTime? now}) async {
    final key = _dayKey(event, now ?? _clock());
    _memoryKeys.add(key);
    await _prefs?.setBool(key, true);
  }

  /// Atomically checks and marks [event] for today, returning `true` only on
  /// the first call for that event on the current calendar day.
  Future<bool> consumeIfEligible(
    CelebrationEvent event, {
    DateTime? now,
  }) async {
    final ts = now ?? _clock();
    if (!shouldCelebrate(event, now: ts)) return false;
    await markCelebrated(event, now: ts);
    return true;
  }
}
