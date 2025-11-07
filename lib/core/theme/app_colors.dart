import 'package:flutter/material.dart';

/// Centralized color palette for the ScanGas application
class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF1B4B66);
  static const Color secondary = Color(0xFF22C55E);
  static const Color primaryGreen = Color(0xFF22C55E); // Same as secondary
  static const Color accent = Color(0xFFE8F4FD);
  
  // Neutral Colors
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color transparent = Colors.transparent;
  
  // Text Colors
  static const Color textPrimary = Color(0xFF1B4B66);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF9CA3AF);
  static const Color textDisabled = Color(0xFFD1D5DB);
  
  // Background Colors
  static const Color background = Color(0xFFE8F4FD);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF8FAFC);
  
  // Border Colors
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderFocused = Color(0xFF1B4B66);
  static const Color borderError = Color(0xFFEF4444);
  
  // Status Colors
  static const Color success = Color(0xFF22C55E);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);
  
  // Psychology-Optimized Consistent Colors (theme-aligned)
  static const Color universalError = Color(0xFFFF8A65); // Warm coral - non-threatening, matches secondary warmth
  static const Color universalSuccess = Color(0xFF22C55E); // Your brand green - dopamine trigger, instant recognition
  static const Color universalInfo = Color(0xFF1B4B66); // Your primary blue - trustworthy, calm guidance
  
  // Legacy colors (deprecated - use universal colors above)
  static const Color userError = Color(0xFFFF8A65); // Now points to universalError
  static const Color serverError = Color(0xFFFF8A65); // Now points to universalError  
  static const Color validationHelper = Color(0xFF1B4B66); // Now points to universalInfo
  static const Color encouragement = Color(0xFF22C55E); // Now points to universalSuccess
  static const Color gentle = Color(0xFF1B4B66); // Now points to universalInfo
  
  // Shadow Colors
  static Color shadowLight = Colors.black.withOpacity(0.04);
  static Color shadowMedium = Colors.black.withOpacity(0.08);
  static Color shadowDark = Colors.black.withOpacity(0.16);
  
  // Button Colors
  static const Color buttonPrimary = Color(0xFF22C55E);
  static const Color buttonSecondary = Color(0xFFFFFFFF);
  static const Color buttonDisabled = Color(0xFFD1D5DB);
  
  // Overlay Colors
  static Color overlay = Colors.black.withOpacity(0.5);
  static Color overlayLight = Colors.black.withOpacity(0.3);
  
  // Gradient Colors
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1B4B66), Color(0xFF2563EB)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const LinearGradient successGradient = LinearGradient(
    colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}