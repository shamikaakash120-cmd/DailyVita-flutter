import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/error_messages.dart';
import '../core/theme/app_theme.dart';
import '../data/sync/sync_service.dart';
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
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  AppLifecycleListener? _lifecycleListener;
  bool _handlingSessionExpiry = false;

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

    ref.listen<SyncState>(syncStateProvider, (prev, next) async {
      if (next.sessionExpired &&
          !(prev?.sessionExpired ?? false) &&
          !_handlingSessionExpiry) {
        _handlingSessionExpiry = true;
        try {
          await ref.read(authRepositoryProvider).logout();
          _scaffoldMessengerKey.currentState
            ?..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text(ErrorMessages.sessionExpired)),
            );
        } finally {
          _handlingSessionExpiry = false;
        }
      }
    });

    return MaterialApp.router(
      scaffoldMessengerKey: _scaffoldMessengerKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
