import 'package:flutter/material.dart';

/// Semantic color tokens for DailyVita.
///
/// All UI colors must reference [AppColors], [AppSemanticColors], or
/// `Theme.of(context).colorScheme` so light and dark themes stay consistent
/// without hard-coded hex values in widgets.
class AppColors {
  const AppColors._();

  // Brand & Light Mode Palette
  static const Color primary = Color(0xFF00796B);
  static const Color primaryTint = Color(0xFFE0F2EF);
  static const Color ink = Color(0xFF1B2B2A);
  static const Color secondaryText = Color(0xFF4A5857);
  static const Color border = Color(0xFFC9D8D5);
  static const Color background = Color(0xFFF6FAF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color error = Color(0xFFB3261E);

  // Dark Mode Palette
  static const Color darkPrimary = Color(0xFF4DB6AC);
  static const Color darkPrimaryTint = Color(0xFF123531);
  static const Color darkInk = Color(0xFFE6F0EE);
  static const Color darkSecondaryText = Color(0xFFA3B8B5);
  static const Color darkBorder = Color(0xFF28403D);
  static const Color darkBackground = Color(0xFF0E1716);
  static const Color darkSurface = Color(0xFF162220);
  static const Color darkError = Color(0xFFF2B8B5);

  // Semantic status accents (Light)
  static const Color success = Color(0xFF1E7E52);
  static const Color successTint = Color(0xFFE3F5EC);
  static const Color warning = Color(0xFF8C4F00);
  static const Color warningTint = Color(0xFFFFF3E0);

  // Semantic status accents (Dark)
  static const Color darkSuccess = Color(0xFF6DD5A0);
  static const Color darkSuccessTint = Color(0xFF123324);
  static const Color darkWarning = Color(0xFFFFB74D);
  static const Color darkWarningTint = Color(0xFF33240E);
}

/// Theme-aware semantic colors exposed via `Theme.of(context).extension<AppSemanticColors>()`.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.successTint,
    required this.warning,
    required this.warningTint,
  });

  final Color success;
  final Color successTint;
  final Color warning;
  final Color warningTint;

  static const AppSemanticColors light = AppSemanticColors(
    success: AppColors.success,
    successTint: AppColors.successTint,
    warning: AppColors.warning,
    warningTint: AppColors.warningTint,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: AppColors.darkSuccess,
    successTint: AppColors.darkSuccessTint,
    warning: AppColors.darkWarning,
    warningTint: AppColors.darkWarningTint,
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successTint,
    Color? warning,
    Color? warningTint,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      successTint: successTint ?? this.successTint,
      warning: warning ?? this.warning,
      warningTint: warningTint ?? this.warningTint,
    );
  }

  @override
  AppSemanticColors lerp(
    covariant ThemeExtension<AppSemanticColors>? other,
    double t,
  ) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t) ?? success,
      successTint: Color.lerp(successTint, other.successTint, t) ?? successTint,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningTint: Color.lerp(warningTint, other.warningTint, t) ?? warningTint,
    );
  }
}
