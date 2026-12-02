import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/app_providers.dart';
import 'router.dart';

/// Root application widget wiring Riverpod theme mode, GoRouter navigation,
/// and app-resume sync triggers.
class DailyVitaApp extends ConsumerStatefulWidget {
  const DailyVitaApp({super.key});

  @override
  ConsumerState<DailyVitaApp> createState() => _DailyVitaAppState();
}

class _DailyVitaAppState extends ConsumerState<DailyVitaApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (ref.read(currentUserIdProvider) != null) {
          ref.read(syncServiceProvider).syncNow();
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Activate sync listener only when a user is signed in.
    if (ref.watch(currentUserIdProvider) != null) {
      ref.watch(syncServiceProvider);
    }

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
