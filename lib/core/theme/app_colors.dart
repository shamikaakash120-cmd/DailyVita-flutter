import 'package:flutter/material.dart';

/// Semantic color tokens for DailyVita.
///
/// All UI colors must reference [AppColors] or `Theme.of(context).colorScheme`
/// so light and dark themes stay consistent without hard-coded hex values.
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

  // Status accents
  static const Color success = Color(0xFF1E7E52);
  static const Color warning = Color(0xFFB26A00);
}
