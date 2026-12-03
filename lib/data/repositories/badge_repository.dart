import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists unlocked badge IDs and unlock timestamps per user.
class BadgeRepository {
  BadgeRepository(this._prefs);

  final SharedPreferences? _prefs;

  static String _storageKey(String userId) => 'dailyvita_badges_$userId';

  Map<String, DateTime> getUnlockedBadges(String userId) {
    final raw = _prefs?.getString(_storageKey(userId));
    if (raw == null || raw.isEmpty) return const <String, DateTime>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const <String, DateTime>{};
      final result = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final key = entry.key?.toString();
        final value = entry.value?.toString();
        if (key == null || value == null) continue;
        final parsed = DateTime.tryParse(value);
        if (parsed != null) {
          result[key] = parsed;
        }
      }
      return result;
    } catch (_) {
      return const <String, DateTime>{};
    }
  }

  Future<void> markBadgesUnlocked(
    String userId,
    List<String> badgeIds, {
    DateTime? unlockedAt,
  }) async {
    if (_prefs == null || badgeIds.isEmpty) return;
    final existing = Map<String, DateTime>.from(getUnlockedBadges(userId));
    final timestamp = unlockedAt ?? DateTime.now();
    var changed = false;
    for (final id in badgeIds) {
      if (!existing.containsKey(id)) {
        existing[id] = timestamp;
        changed = true;
      }
    }
    if (!changed) return;

    final encoded = jsonEncode(
      existing.map((key, value) => MapEntry(key, value.toIso8601String())),
    );
    await _prefs.setString(_storageKey(userId), encoded);
  }
}
