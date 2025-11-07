import 'package:flutter/material.dart';
import '../constants/app_constants.dart';

/// Helper class for responsive design calculations and utilities
class ResponsiveHelper {
  // Private constructor to prevent instantiation
  ResponsiveHelper._();
  
  /// Check if the screen height is considered small
  static bool isSmallScreen(BuildContext context) {
    return MediaQuery.of(context).size.height < AppConstants.smallScreenHeight;
  }
  
  /// Check if the screen height is considered very small
  static bool isVerySmallScreen(BuildContext context) {
    return MediaQuery.of(context).size.height < AppConstants.verySmallScreenHeight;
  }
  
  /// Get responsive padding based on screen size
  static EdgeInsets getResponsivePadding(
    BuildContext context, {
    double defaultPadding = AppConstants.defaultPadding,
    double smallScreenPadding = 16.0,
  }) {
    return EdgeInsets.all(
      isSmallScreen(context) ? smallScreenPadding : defaultPadding,
    );
  }
  
  /// Get responsive margin based on screen size
  static EdgeInsets getResponsiveMargin(
    BuildContext context, {
    double defaultMargin = AppConstants.defaultPadding,
    double smallScreenMargin = 16.0,
  }) {
    return EdgeInsets.all(
      isSmallScreen(context) ? smallScreenMargin : defaultMargin,
    );
  }
  
  /// Get responsive font size based on screen height
  static double getResponsiveFontSize(
    BuildContext context,
    double baseFontSize, {
    double? smallScreenFontSize,
  }) {
    if (isSmallScreen(context)) {
      return smallScreenFontSize ?? baseFontSize - 2;
    }
    return baseFontSize;
  }
  
  /// Get responsive height for buttons
  static double getResponsiveButtonHeight(BuildContext context) {
    return isSmallScreen(context) 
        ? AppConstants.smallButtonHeight 
        : AppConstants.buttonHeight;
  }
  
  /// Get responsive spacing between elements
  static double getResponsiveSpacing(
    BuildContext context, {
    double defaultSpacing = 16.0,
    double smallScreenSpacing = 12.0,
  }) {
    return isSmallScreen(context) ? smallScreenSpacing : defaultSpacing;
  }
  
  /// Get responsive icon size
  static double getResponsiveIconSize(
    BuildContext context, {
    double defaultSize = 24.0,
    double smallScreenSize = 20.0,
  }) {
    return isSmallScreen(context) ? smallScreenSize : defaultSize;
  }
  
  /// Get screen width breakpoints for different layouts
  static bool isMobileLayout(BuildContext context) {
    return MediaQuery.of(context).size.width < 768;
  }
  
  static bool isTabletLayout(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= 768 && width < 1024;
  }
  
  static bool isDesktopLayout(BuildContext context) {
    return MediaQuery.of(context).size.width >= 1024;
  }
  
  /// Get responsive container constraints
  static BoxConstraints getResponsiveConstraints(
    BuildContext context, {
    double? maxWidth,
    double? maxHeight,
    double maxWidthPercent = 0.9,
    double maxHeightPercent = 0.8,
  }) {
    final screenSize = MediaQuery.of(context).size;
    return BoxConstraints(
      maxWidth: maxWidth ?? screenSize.width * maxWidthPercent,
      maxHeight: maxHeight ?? screenSize.height * maxHeightPercent,
    );
  }
  
  /// Get responsive border radius
  static double getResponsiveBorderRadius(
    BuildContext context, {
    double defaultRadius = AppConstants.defaultRadius,
    double smallScreenRadius = 12.0,
  }) {
    return isSmallScreen(context) ? smallScreenRadius : defaultRadius;
  }
  
  /// Get responsive elevation for shadows
  static double getResponsiveElevation(
    BuildContext context, {
    double defaultElevation = 4.0,
    double smallScreenElevation = 2.0,
  }) {
    return isSmallScreen(context) ? smallScreenElevation : defaultElevation;
  }
  
  /// Calculate dynamic size based on screen dimensions
  static Size getResponsiveSize(
    BuildContext context, {
    required double widthPercent,
    required double heightPercent,
    Size? minSize,
    Size? maxSize,
  }) {
    final screenSize = MediaQuery.of(context).size;
    double width = screenSize.width * widthPercent;
    double height = screenSize.height * heightPercent;
    
    if (minSize != null) {
      width = width.clamp(minSize.width, double.infinity);
      height = height.clamp(minSize.height, double.infinity);
    }
    
    if (maxSize != null) {
      width = width.clamp(0.0, maxSize.width);
      height = height.clamp(0.0, maxSize.height);
    }
    
    return Size(width, height);
  }
  
  /// Get safe area insets with fallback values
  static EdgeInsets getSafeAreaInsets(
    BuildContext context, {
    EdgeInsets fallback = const EdgeInsets.all(16.0),
  }) {
    final mediaQuery = MediaQuery.of(context);
    return EdgeInsets.only(
      top: mediaQuery.padding.top > 0 ? mediaQuery.padding.top : fallback.top,
      bottom: mediaQuery.padding.bottom > 0 ? mediaQuery.padding.bottom : fallback.bottom,
      left: mediaQuery.padding.left > 0 ? mediaQuery.padding.left : fallback.left,
      right: mediaQuery.padding.right > 0 ? mediaQuery.padding.right : fallback.right,
    );
  }
  
  /// Get responsive columns for grid layouts
  static int getResponsiveColumns(
    BuildContext context, {
    int mobileColumns = 2,
    int tabletColumns = 3,
    int desktopColumns = 4,
  }) {
    if (isDesktopLayout(context)) return desktopColumns;
    if (isTabletLayout(context)) return tabletColumns;
    return mobileColumns;
  }
  
  /// Get responsive aspect ratio for images/cards
  static double getResponsiveAspectRatio(
    BuildContext context, {
    double defaultRatio = 16 / 9,
    double mobileRatio = 4 / 3,
  }) {
    return isMobileLayout(context) ? mobileRatio : defaultRatio;
  }
}