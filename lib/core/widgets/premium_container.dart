import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Premium container widget with consistent styling for card-like layouts
class PremiumContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final double? width;
  final double? height;
  final Color? backgroundColor;
  final List<BoxShadow>? boxShadow;
  final double borderRadius;
  final Border? border;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final bool showShadow;
  final PremiumContainerStyle style;
  
  const PremiumContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.backgroundColor,
    this.boxShadow,
    this.borderRadius = AppConstants.largeRadius,
    this.border,
    this.gradient,
    this.onTap,
    this.showShadow = true,
    this.style = PremiumContainerStyle.elevated,
  });
  
  /// Factory constructor for main content containers
  factory PremiumContainer.main({
    required Widget child,
    EdgeInsets? padding,
    EdgeInsets? margin,
    double? width,
    double? height,
    VoidCallback? onTap,
  }) {
    return PremiumContainer(
      style: PremiumContainerStyle.elevated,
      padding: padding ?? const EdgeInsets.all(AppConstants.largeRadius),
      margin: margin ?? const EdgeInsets.fromLTRB(
        AppConstants.defaultPadding,
        10,
        AppConstants.defaultPadding,
        0,
      ),
      width: width,
      height: height,
      onTap: onTap,
      child: child,
    );
  }
  
  /// Factory constructor for card-style containers
  factory PremiumContainer.card({
    required Widget child,
    EdgeInsets? padding,
    EdgeInsets? margin,
    double? width,
    double? height,
    VoidCallback? onTap,
  }) {
    return PremiumContainer(
      style: PremiumContainerStyle.card,
      borderRadius: AppConstants.defaultRadius,
      padding: padding ?? const EdgeInsets.all(AppConstants.defaultPadding),
      margin: margin,
      width: width,
      height: height,
      onTap: onTap,
      child: child,
    );
  }
  
  /// Factory constructor for subtle containers
  factory PremiumContainer.subtle({
    required Widget child,
    EdgeInsets? padding,
    EdgeInsets? margin,
    double? width,
    double? height,
    VoidCallback? onTap,
  }) {
    return PremiumContainer(
      style: PremiumContainerStyle.subtle,
      borderRadius: AppConstants.defaultRadius,
      padding: padding ?? const EdgeInsets.all(AppConstants.defaultPadding),
      margin: margin,
      width: width,
      height: height,
      onTap: onTap,
      showShadow: false,
      child: child,
    );
  }
  
  /// Factory constructor for bottom navigation
  factory PremiumContainer.bottomNav({
    required Widget child,
    EdgeInsets? padding,
    EdgeInsets? margin,
  }) {
    return PremiumContainer(
      style: PremiumContainerStyle.elevated,
      borderRadius: AppConstants.defaultPadding,
      padding: padding ?? const EdgeInsets.symmetric(vertical: 8),
      margin: margin ?? const EdgeInsets.fromLTRB(
        AppConstants.defaultPadding,
        AppConstants.defaultPadding,
        AppConstants.defaultPadding,
        AppConstants.defaultPadding,
      ),
      child: child,
    );
  }
  
  Color _getBackgroundColor() {
    if (backgroundColor != null) return backgroundColor!;
    
    switch (style) {
      case PremiumContainerStyle.elevated:
        return AppColors.surface;
      case PremiumContainerStyle.card:
        return AppColors.surface;
      case PremiumContainerStyle.subtle:
        return AppColors.surfaceVariant;
      case PremiumContainerStyle.transparent:
        return AppColors.transparent;
    }
  }
  
  List<BoxShadow> _getBoxShadow() {
    if (boxShadow != null) return boxShadow!;
    if (!showShadow) return [];
    
    switch (style) {
      case PremiumContainerStyle.elevated:
        return AppTheme.heavyShadow;
      case PremiumContainerStyle.card:
        return AppTheme.mediumShadow;
      case PremiumContainerStyle.subtle:
        return AppTheme.lightShadow;
      case PremiumContainerStyle.transparent:
        return [];
    }
  }
  
  @override
  Widget build(BuildContext context) {
    Widget container = Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? _getBackgroundColor() : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: border,
        boxShadow: _getBoxShadow(),
      ),
      child: child,
    );
    
    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: container,
      );
    }
    
    return container;
  }
}

enum PremiumContainerStyle {
  elevated,
  card,
  subtle,
  transparent,
}