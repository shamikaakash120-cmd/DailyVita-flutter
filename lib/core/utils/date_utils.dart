import 'package:intl/intl.dart';

/// Date formatting and day-boundary helpers used across queries and UI.
class AppDateUtils {
  const AppDateUtils._();

  static final DateFormat _dayFormat = DateFormat('EEE, MMM d');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  static String formatDay(DateTime date) => _dayFormat.format(date);

  static String formatTime(DateTime date) => _timeFormat.format(date);

  static DateTime startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
