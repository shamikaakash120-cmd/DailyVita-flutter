import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/vita_loader.dart';

/// Minimal splash screen shown while FirebaseAuth resolves initial auth state.
class AuthSplashScreen extends StatelessWidget {
  const AuthSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'DailyVita logo',
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.primary, width: 8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const VitaLoader(message: 'Loading ${AppConstants.appName}...'),
            ],
          ),
        ),
      ),
    );
  }
}
