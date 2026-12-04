import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import 'vita_button.dart';

/// Friendly fallback widget used by [ErrorWidget.builder] in release mode
/// and by error boundaries when a subtree fails to render.
class VitaErrorFallback extends StatelessWidget {
  const VitaErrorFallback({
    super.key,
    this.message = 'Something went wrong',
    this.onGoHome,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onGoHome;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: colors.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.pagePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: colors.error,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (onRetry != null || onGoHome != null) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onRetry != null)
                      VitaButton(
                        label: 'Try again',
                        fullWidth: false,
                        onPressed: onRetry,
                      ),
                    if (onGoHome != null)
                      VitaButton(
                        label: 'Go to Home',
                        variant: VitaButtonVariant.outlined,
                        fullWidth: false,
                        onPressed: onGoHome,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
