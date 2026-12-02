import 'package:flutter/material.dart';

/// Shared mood levels (1-5) used across Mood Journal and Dashboard.
enum MoodLevel {
  rough(1, 'Rough', Icons.sentiment_very_dissatisfied),
  low(2, 'Low', Icons.sentiment_dissatisfied),
  okay(3, 'Okay', Icons.sentiment_neutral),
  good(4, 'Good', Icons.sentiment_satisfied),
  great(5, 'Great', Icons.sentiment_very_satisfied);

  const MoodLevel(this.value, this.label, this.icon);

  final int value;
  final String label;
  final IconData icon;

  /// Maps a numeric mood score (1-5) to its [MoodLevel], clamping out-of-range values.
  static MoodLevel fromValue(int value) {
    final clamped = value.clamp(1, 5);
    return MoodLevel.values.firstWhere((level) => level.value == clamped);
  }

  /// Returns a human-readable label for [value], or `'Not logged'` when null.
  static String labelFor(int? value) {
    if (value == null) return 'Not logged';
    return fromValue(value).label;
  }
}
