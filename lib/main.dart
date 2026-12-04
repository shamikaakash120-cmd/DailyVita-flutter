import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/services/notification_service.dart';
import 'core/utils/app_logger.dart';
import 'core/widgets/vita_error_fallback.dart';
import 'firebase_options.dart';
import 'providers/app_providers.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        AppLogger.instance.error(
          'FlutterError',
          details.exceptionAsString(),
          details.exception,
          details.stack,
        );
        if (kDebugMode) {
          FlutterError.presentError(details);
        }
      };

      PlatformDispatcher.instance.onError = (error, stack) {
        AppLogger.instance.error(
          'PlatformDispatcher',
          'Unhandled platform error',
          error,
          stack,
        );
        return true;
      };

      if (kReleaseMode) {
        ErrorWidget.builder = (details) => const VitaErrorFallback(
              message: 'Something went wrong',
            );
      }

      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final prefs = await SharedPreferences.getInstance();
      final notificationService = NotificationService();
      await notificationService.init();

      // Reschedule daily reminders on app start when enabled.
      final savedReminders = ReminderSettings.decode(
        prefs.getString(ReminderSettingsNotifier.storageKey),
      );
      if (savedReminders.masterEnabled) {
        await notificationService.syncReminders(savedReminders);
      }

      runApp(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            notificationServiceProvider.overrideWithValue(notificationService),
          ],
          child: const DailyVitaApp(),
        ),
      );
    },
    (error, stack) {
      AppLogger.instance.error(
        'runZonedGuarded',
        'Uncaught zone error',
        error,
        stack,
      );
    },
  );
}
