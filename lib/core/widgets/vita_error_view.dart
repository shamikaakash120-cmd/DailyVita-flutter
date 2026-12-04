import 'package:flutter/material.dart';

import 'vita_button.dart';

/// Friendly error view with an optional retry action.
class VitaErrorView extends StatelessWidget {
  const VitaErrorView({
    super.key,
    this.title = 'Something went wrong',
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.onGoBack,
    this.goBackLabel = 'Go back',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final VoidCallback? onGoBack;
  final String goBackLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      liveRegion: true,
      label: '$title. $message',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: colors.error),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (onRetry != null || onGoBack != null) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onRetry != null)
                      VitaButton(
                        label: retryLabel,
                        icon: Icons.refresh,
                        variant: VitaButtonVariant.outlined,
                        fullWidth: false,
                        onPressed: onRetry,
                      ),
                    if (onGoBack != null)
                      VitaButton(
                        label: goBackLabel,
                        icon: Icons.arrow_back,
                        variant: VitaButtonVariant.outlined,
                        fullWidth: false,
                        onPressed: onGoBack,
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
