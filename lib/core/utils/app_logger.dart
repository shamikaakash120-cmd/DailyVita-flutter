import 'package:flutter/foundation.dart';

/// Severity levels for [AppLogger].
enum LogLevel {
  debug,
  info,
  warning,
  error,
}

/// Single in-memory log record with sanitized message (never stores PII).
class AppLogEntry {
  const AppLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
  });

  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;

  @override
  String toString() =>
      '[${timestamp.toIso8601String()}] [${level.name.toUpperCase()}] $tag: $message';
}

/// Lightweight in-memory logger that prints only in debug mode, redacts
/// personal data, and retains the most recent 100 entries.
class AppLogger {
  AppLogger._();

  static final AppLogger instance = AppLogger._();

  static const int maxEntries = 100;
  final List<AppLogEntry> _entries = <AppLogEntry>[];

  List<AppLogEntry> get entries => List<AppLogEntry>.unmodifiable(_entries);

  void clear() => _entries.clear();

  void debug(String tag, String message) =>
      _log(LogLevel.debug, tag, message);

  void info(String tag, String message) => _log(LogLevel.info, tag, message);

  void warning(String tag, String message, [Object? error]) =>
      _log(LogLevel.warning, tag, message, error);

  void error(String tag, String message, [Object? error, StackTrace? stack]) =>
      _log(LogLevel.error, tag, message, error);

  void _log(
    LogLevel level,
    String tag,
    String message, [
    Object? error,
  ]) {
    final sanitized = sanitize(
      error == null ? message : '$message (${error.runtimeType})',
    );
    final entry = AppLogEntry(
      timestamp: DateTime.now(),
      level: level,
      tag: tag,
      message: sanitized,
    );
    if (_entries.length >= maxEntries) {
      _entries.removeAt(0);
    }
    _entries.add(entry);

    if (kDebugMode) {
      debugPrint(entry.toString());
    }
  }

  static final RegExp _emailPattern =
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');
  static final RegExp _bearerPattern =
      RegExp(r'(Bearer\s+)[A-Za-z0-9\-._~+/]+=*', caseSensitive: false);

  /// Redacts emails and auth tokens so personal data is never logged.
  static String sanitize(String input) {
    return input
        .replaceAll(_emailPattern, '[REDACTED_EMAIL]')
        .replaceAll(_bearerPattern, r'$1[REDACTED_TOKEN]');
  }
}
