/// Application-wide constants for DailyVita.
class AppConstants {
  const AppConstants._();

  static const String appName = 'DailyVita';
  static const String appVersion = '1.0.0';
  static const String tagline = 'Your daily health, in one place.';

  // Default daily targets used when a user has not customized goals yet.
  static const int defaultDailyCalorieGoal = 2200;
  static const int defaultDailyWaterMlGoal = 2500;
  static const double defaultDailySleepHoursGoal = 8.0;
  static const int defaultDailyWorkoutMinutesGoal = 30;

  // Layout and touch-target standards.
  static const double cardRadius = 16.0;
  static const double buttonRadius = 12.0;
  static const double minTouchTarget = 48.0;
  static const double pagePadding = 16.0;

  // Local database filename.
  static const String localDbName = 'daily_vita.sqlite';
}
