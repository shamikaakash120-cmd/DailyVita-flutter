import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

enum VitaButtonVariant {
  filled,
  outlined,
  destructive,
}

/// Accessible primary, outlined, and destructive button with a 48px minimum height.
class VitaButton extends StatelessWidget {
  const VitaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = VitaButtonVariant.filled,
    this.isLoading = false,
    this.icon,
    this.fullWidth = true,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final VitaButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final bool fullWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final effectiveOnPressed = isLoading ? null : onPressed;

    final child = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: variant == VitaButtonVariant.outlined
                  ? colors.primary
                  : (variant == VitaButtonVariant.destructive
                      ? colors.onError
                      : colors.onPrimary),
            ),
          )
        : Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    final Widget button = switch (variant) {
      VitaButtonVariant.filled => ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            minimumSize: Size(
              fullWidth ? double.infinity : AppConstants.minTouchTarget,
              AppConstants.minTouchTarget,
            ),
          ),
          child: child,
        ),
      VitaButtonVariant.outlined => OutlinedButton(
          onPressed: effectiveOnPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: Size(
              fullWidth ? double.infinity : AppConstants.minTouchTarget,
              AppConstants.minTouchTarget,
            ),
          ),
          child: child,
        ),
      VitaButtonVariant.destructive => ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
            minimumSize: Size(
              fullWidth ? double.infinity : AppConstants.minTouchTarget,
              AppConstants.minTouchTarget,
            ),
          ),
          child: child,
        ),
    };

    return Semantics(
      button: true,
      enabled: effectiveOnPressed != null,
      label: semanticLabel ?? label,
      child: button,
    );
  }
}
