import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../utils/app_logger.dart';

/// Hour/minute pair for a daily local reminder.
class ReminderTime {
  const ReminderTime({required this.hour, required this.minute});

  final int hour;
  final int minute;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'hour': hour,
        'minute': minute,
      };

  factory ReminderTime.fromJson(
    Map<String, dynamic> json, {
    required ReminderTime fallback,
  }) {
    final h = json['hour'];
    final m = json['minute'];
    if (h is int && m is int && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
      return ReminderTime(hour: h, minute: m);
    }
    return fallback;
  }

  @override
  bool operator ==(Object other) {
    return other is ReminderTime && other.hour == hour && other.minute == minute;
  }

  @override
  int get hashCode => Object.hash(hour, minute);
}

/// Persisted reminder preferences for water, workout, and meals.
class ReminderSettings {
  const ReminderSettings({
    this.masterEnabled = false,
    this.waterEnabled = true,
    this.workoutEnabled = true,
    this.workoutTime = const ReminderTime(hour: 17, minute: 30),
    this.mealsEnabled = true,
    this.mealsTime = const ReminderTime(hour: 20, minute: 0),
  });

  final bool masterEnabled;
  final bool waterEnabled;
  final bool workoutEnabled;
  final ReminderTime workoutTime;
  final bool mealsEnabled;
  final ReminderTime mealsTime;

  static const List<ReminderTime> waterTimes = <ReminderTime>[
    ReminderTime(hour: 10, minute: 0),
    ReminderTime(hour: 14, minute: 0),
    ReminderTime(hour: 18, minute: 0),
  ];

  ReminderSettings copyWith({
    bool? masterEnabled,
    bool? waterEnabled,
    bool? workoutEnabled,
    ReminderTime? workoutTime,
    bool? mealsEnabled,
    ReminderTime? mealsTime,
  }) {
    return ReminderSettings(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      waterEnabled: waterEnabled ?? this.waterEnabled,
      workoutEnabled: workoutEnabled ?? this.workoutEnabled,
      workoutTime: workoutTime ?? this.workoutTime,
      mealsEnabled: mealsEnabled ?? this.mealsEnabled,
      mealsTime: mealsTime ?? this.mealsTime,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'masterEnabled': masterEnabled,
        'waterEnabled': waterEnabled,
        'workoutEnabled': workoutEnabled,
        'workoutTime': workoutTime.toJson(),
        'mealsEnabled': mealsEnabled,
        'mealsTime': mealsTime.toJson(),
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    final workoutMap = json['workoutTime'];
    final mealsMap = json['mealsTime'];
    return ReminderSettings(
      masterEnabled: json['masterEnabled'] == true,
      waterEnabled: json['waterEnabled'] is bool
          ? json['waterEnabled'] as bool
          : true,
      workoutEnabled: json['workoutEnabled'] is bool
          ? json['workoutEnabled'] as bool
          : true,
      workoutTime: workoutMap is Map<String, dynamic>
          ? ReminderTime.fromJson(
              workoutMap,
              fallback: const ReminderTime(hour: 17, minute: 30),
            )
          : const ReminderTime(hour: 17, minute: 30),
      mealsEnabled: json['mealsEnabled'] is bool
          ? json['mealsEnabled'] as bool
          : true,
      mealsTime: mealsMap is Map<String, dynamic>
          ? ReminderTime.fromJson(
              mealsMap,
              fallback: const ReminderTime(hour: 20, minute: 0),
            )
          : const ReminderTime(hour: 20, minute: 0),
    );
  }

  String encode() => jsonEncode(toJson());

  static ReminderSettings decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ReminderSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ReminderSettings.fromJson(decoded);
      }
    } catch (_) {
      // Fallback to defaults if stored payload is malformed.
    }
    return const ReminderSettings();
  }

  @override
  bool operator ==(Object other) {
    return other is ReminderSettings &&
        other.masterEnabled == masterEnabled &&
        other.waterEnabled == waterEnabled &&
        other.workoutEnabled == workoutEnabled &&
        other.workoutTime == workoutTime &&
        other.mealsEnabled == mealsEnabled &&
        other.mealsTime == mealsTime;
  }

  @override
  int get hashCode => Object.hash(
        masterEnabled,
        waterEnabled,
        workoutEnabled,
        workoutTime,
        mealsEnabled,
        mealsTime,
      );
}

/// Notification IDs reserved for DailyVita daily reminders.
class ReminderNotificationIds {
  const ReminderNotificationIds._();

  static const int waterMorning = 101;
  static const int waterAfternoon = 102;
  static const int waterEvening = 103;
  static const int workout = 201;
  static const int meals = 301;
}

/// Wraps [FlutterLocalNotificationsPlugin] for inexact daily local reminders.
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const String _channelId = 'dailyvita_reminders';
  static const String _channelName = 'Daily Reminders';
  static const String _channelDescription =
      'Daily hydration, workout, and meal logging reminders';

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (error) {
        AppLogger.instance.warning(
          'NotificationService',
          'Using UTC timezone fallback',
          error,
        );
        tz.setLocalLocation(tz.UTC);
      }

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } catch (error) {
      AppLogger.instance.warning(
        'NotificationService',
        'Unable to initialize notifications',
        error,
      );
    }
  }

  Future<bool> requestPermission() async {
    try {
      if (!_initialized) {
        await init();
      }
      if (defaultTargetPlatform != TargetPlatform.android) {
        return true;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return false;
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    } catch (error) {
      AppLogger.instance.warning(
        'NotificationService',
        'Notification permission request failed',
        error,
      );
      return false;
    }
  }

  Future<void> scheduleDailyReminder({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!_initialized) {
      await init();
    }

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (error) {
      AppLogger.instance.warning(
        'NotificationService',
        'Could not schedule reminder $id',
        error,
      );
    }
  }

  Future<void> cancel(int id) async {
    try {
      if (!_initialized) {
        await init();
      }
      await _plugin.cancel(id: id);
    } catch (error) {
      AppLogger.instance.warning(
        'NotificationService',
        'Could not cancel reminder $id',
        error,
      );
    }
  }

  Future<void> cancelAll() async {
    try {
      if (!_initialized) {
        await init();
      }
      await _plugin.cancelAll();
    } catch (error) {
      AppLogger.instance.warning(
        'NotificationService',
        'Could not cancel reminders',
        error,
      );
    }
  }

  /// Applies [settings] by cancelling existing reminders and scheduling active ones.
  Future<void> syncReminders(
    ReminderSettings settings, {
    String? plannedWorkoutTitle,
  }) async {
    await cancelAll();
    if (!settings.masterEnabled) return;

    if (settings.waterEnabled) {
      const waterIds = <int>[
        ReminderNotificationIds.waterMorning,
        ReminderNotificationIds.waterAfternoon,
        ReminderNotificationIds.waterEvening,
      ];
      for (var i = 0; i < ReminderSettings.waterTimes.length; i++) {
        final t = ReminderSettings.waterTimes[i];
        await scheduleDailyReminder(
          id: waterIds[i],
          hour: t.hour,
          minute: t.minute,
          title: 'Hydration reminder',
          body: 'Time for a glass of water',
        );
      }
    }

    if (settings.workoutEnabled) {
      final hasPlan =
          plannedWorkoutTitle != null && plannedWorkoutTitle.trim().isNotEmpty;
      await scheduleDailyReminder(
        id: ReminderNotificationIds.workout,
        hour: settings.workoutTime.hour,
        minute: settings.workoutTime.minute,
        title: 'Workout reminder',
        body: hasPlan
            ? 'Time for ${plannedWorkoutTitle.trim()}'
            : 'Your workout is waiting',
      );
    }

    if (settings.mealsEnabled) {
      await scheduleDailyReminder(
        id: ReminderNotificationIds.meals,
        hour: settings.mealsTime.hour,
        minute: settings.mealsTime.minute,
        title: 'Meal check-in',
        body: "Don't forget to log your meals",
      );
    }
  }
}
