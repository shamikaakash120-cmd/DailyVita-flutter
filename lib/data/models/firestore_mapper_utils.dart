import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

/// Shared parsing helpers for Firestore <-> Drift model mappers.
class FirestoreMapperUtils {
  const FirestoreMapperUtils._();

  static Timestamp toTimestamp(DateTime dateTime) =>
      Timestamp.fromDate(dateTime.toUtc());

  static DateTime parseTimestamp(Object? raw, {DateTime? fallback}) {
    if (raw is Timestamp) return raw.toDate().toLocal();
    if (raw is DateTime) return raw.toLocal();
    if (raw is String) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) return parsed.toLocal();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true).toLocal();
    }
    return fallback ?? DateTime.now();
  }

  static String parseString(Object? raw, {String fallback = ''}) =>
      raw is String ? raw : (raw?.toString() ?? fallback);

  static String? parseNullableString(Object? raw) {
    if (raw == null) return null;
    if (raw is String) return raw;
    return raw.toString();
  }

  static int parseInt(Object? raw, {int fallback = 0}) {
    if (raw is int) return raw;
    if (raw is num) {
      if (raw.isNaN || raw.isInfinite) return fallback;
      return raw.toInt();
    }
    if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
    return fallback;
  }

  static double parseDouble(Object? raw, {double fallback = 0.0}) {
    if (raw is double) {
      return (raw.isNaN || raw.isInfinite) ? fallback : raw;
    }
    if (raw is num) {
      final d = raw.toDouble();
      return (d.isNaN || d.isInfinite) ? fallback : d;
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      if (parsed == null || parsed.isNaN || parsed.isInfinite) return fallback;
      return parsed;
    }
    return fallback;
  }

  static int? parseNullableInt(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) {
      if (raw.isNaN || raw.isInfinite) return null;
      return raw.toInt();
    }
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static double? parseNullableDouble(Object? raw) {
    if (raw == null) return null;
    if (raw is double) {
      return (raw.isNaN || raw.isInfinite) ? null : raw;
    }
    if (raw is num) {
      final d = raw.toDouble();
      return (d.isNaN || d.isInfinite) ? null : d;
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
      return parsed;
    }
    return null;
  }

  static bool parseBool(Object? raw, {bool fallback = false}) {
    if (raw is bool) return raw;
    return fallback;
  }

  static T parseEnum<T extends Enum>(
    Object? raw,
    List<T> values,
    T fallback,
  ) {
    if (raw is String) {
      for (final value in values) {
        if (value.name == raw) return value;
      }
    }
    return fallback;
  }

  static Value<T?> nullableValue<T>(T? value) =>
      value == null ? const Value.absent() : Value(value);
}
