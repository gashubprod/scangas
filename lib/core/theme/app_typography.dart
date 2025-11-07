import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Centralized typography system for consistent text styling
class AppTypography {
  // Font Weights
  static const FontWeight light = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight extraBold = FontWeight.w800;
  
  // Letter Spacing
  static const double tightSpacing = -0.5;
  static const double normalSpacing = -0.3;
  static const double wideSpacing = -0.1;
  static const double defaultSpacing = -0.2;
  
  // Line Heights
  static const double compactHeight = 1.2;
  static const double normalHeight = 1.4;
  static const double relaxedHeight = 1.6;
  
  // Responsive font sizes helper
  static double getResponsiveFontSize(BuildContext context, double baseSize) {
    final screenHeight = MediaQuery.of(context).size.height;
    return screenHeight > 700 ? baseSize : baseSize - 2;
  }
  
  // Heading Styles
  static TextStyle h1(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 32),
    fontWeight: bold,
    color: AppColors.textPrimary,
    letterSpacing: tightSpacing,
    height: compactHeight,
  );
  
  static TextStyle h2(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 28),
    fontWeight: bold,
    color: AppColors.textPrimary,
    letterSpacing: tightSpacing,
    height: compactHeight,
  );
  
  static TextStyle h3(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 24),
    fontWeight: bold,
    color: AppColors.textPrimary,
    letterSpacing: normalSpacing,
    height: compactHeight,
  );
  
  static TextStyle h4(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 20),
    fontWeight: semiBold,
    color: AppColors.textPrimary,
    letterSpacing: normalSpacing,
    height: normalHeight,
  );
  
  static TextStyle h5(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 18),
    fontWeight: semiBold,
    color: AppColors.textPrimary,
    letterSpacing: normalSpacing,
    height: normalHeight,
  );
  
  static TextStyle h6(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 16),
    fontWeight: semiBold,
    color: AppColors.textPrimary,
    letterSpacing: defaultSpacing,
    height: normalHeight,
  );
  
  // Body Text Styles
  static TextStyle bodyLarge(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 16),
    fontWeight: regular,
    color: AppColors.textPrimary,
    letterSpacing: defaultSpacing,
    height: normalHeight,
  );
  
  static TextStyle bodyMedium(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 15),
    fontWeight: regular,
    color: AppColors.textSecondary,
    letterSpacing: wideSpacing,
    height: normalHeight,
  );
  
  static TextStyle bodySmall(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 14),
    fontWeight: regular,
    color: AppColors.textSecondary,
    letterSpacing: wideSpacing,
    height: normalHeight,
  );
  
  // Label Styles
  static TextStyle labelLarge(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 16),
    fontWeight: semiBold,
    color: AppColors.textPrimary,
    letterSpacing: defaultSpacing,
  );
  
  static TextStyle labelMedium(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 14),
    fontWeight: medium,
    color: AppColors.textSecondary,
    letterSpacing: wideSpacing,
  );
  
  static TextStyle labelSmall(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 12),
    fontWeight: medium,
    color: AppColors.textSecondary,
    letterSpacing: wideSpacing,
  );
  
  // Button Styles
  static TextStyle buttonLarge(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 18),
    fontWeight: bold,
    color: AppColors.white,
    letterSpacing: normalSpacing,
  );
  
  static TextStyle buttonMedium(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 16),
    fontWeight: bold,
    color: AppColors.white,
    letterSpacing: normalSpacing,
  );
  
  static TextStyle buttonSmall(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 14),
    fontWeight: semiBold,
    color: AppColors.white,
    letterSpacing: defaultSpacing,
  );
  
  // Special Styles
  static TextStyle hint(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 16),
    fontWeight: regular,
    color: AppColors.textHint,
    letterSpacing: defaultSpacing,
  );
  
  static TextStyle error(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 14),
    fontWeight: medium,
    color: AppColors.error,
    letterSpacing: wideSpacing,
  );
  
  static TextStyle caption(BuildContext context) => TextStyle(
    fontSize: getResponsiveFontSize(context, 13),
    fontWeight: regular,
    color: AppColors.textSecondary,
    letterSpacing: wideSpacing,
    height: normalHeight,
  );
}