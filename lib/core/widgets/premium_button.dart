import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_theme.dart';

/// Premium button widget with consistent styling and behavior
class PremiumButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isEnabled;
  final PremiumButtonStyle style;
  final PremiumButtonSize size;
  final IconData? icon;
  final double? width;
  final EdgeInsets? padding;
  
  const PremiumButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isEnabled = true,
    this.style = PremiumButtonStyle.primary,
    this.size = PremiumButtonSize.large,
    this.icon,
    this.width,
    this.padding,
  });
  
  /// Factory constructor for primary button
  factory PremiumButton.primary({
    required String text,
    VoidCallback? onPressed,
    bool isLoading = false,
    bool isEnabled = true,
    PremiumButtonSize size = PremiumButtonSize.large,
    IconData? icon,
    double? width,
  }) {
    return PremiumButton(
      text: text,
      onPressed: onPressed,
      isLoading: isLoading,
      isEnabled: isEnabled,
      style: PremiumButtonStyle.primary,
      size: size,
      icon: icon,
      width: width,
    );
  }
  
  /// Factory constructor for secondary button
  factory PremiumButton.secondary({
    required String text,
    VoidCallback? onPressed,
    bool isLoading = false,
    bool isEnabled = true,
    PremiumButtonSize size = PremiumButtonSize.large,
    IconData? icon,
    double? width,
  }) {
    return PremiumButton(
      text: text,
      onPressed: onPressed,
      isLoading: isLoading,
      isEnabled: isEnabled,
      style: PremiumButtonStyle.secondary,
      size: size,
      icon: icon,
      width: width,
    );
  }
  
  /// Factory constructor for outline button
  factory PremiumButton.outline({
    required String text,
    VoidCallback? onPressed,
    bool isLoading = false,
    bool isEnabled = true,
    PremiumButtonSize size = PremiumButtonSize.large,
    IconData? icon,
    double? width,
  }) {
    return PremiumButton(
      text: text,
      onPressed: onPressed,
      isLoading: isLoading,
      isEnabled: isEnabled,
      style: PremiumButtonStyle.outline,
      size: size,
      icon: icon,
      width: width,
    );
  }
  
  bool get _isInteractive => isEnabled && !isLoading && onPressed != null;
  
  double _getHeight(BuildContext context) {
    switch (size) {
      case PremiumButtonSize.small:
        return AppConstants.smallButtonHeight;
      case PremiumButtonSize.medium:
        return MediaQuery.of(context).size.height > AppConstants.smallScreenHeight ? 52 : 48;
      case PremiumButtonSize.large:
        return MediaQuery.of(context).size.height > AppConstants.smallScreenHeight 
            ? AppConstants.buttonHeight : 52;
    }
  }
  
  Color _getBackgroundColor() {
    if (!_isInteractive) return AppColors.buttonDisabled;
    
    switch (style) {
      case PremiumButtonStyle.primary:
        return AppColors.buttonPrimary;
      case PremiumButtonStyle.secondary:
        return AppColors.buttonSecondary;
      case PremiumButtonStyle.outline:
        return AppColors.transparent;
    }
  }
  
  Color _getForegroundColor() {
    if (!_isInteractive) return AppColors.textDisabled;
    
    switch (style) {
      case PremiumButtonStyle.primary:
        return AppColors.white;
      case PremiumButtonStyle.secondary:
        return AppColors.textPrimary;
      case PremiumButtonStyle.outline:
        return AppColors.textPrimary;
    }
  }
  
  TextStyle _getTextStyle(BuildContext context) {
    TextStyle baseStyle;
    switch (size) {
      case PremiumButtonSize.small:
        baseStyle = AppTypography.buttonSmall(context);
        break;
      case PremiumButtonSize.medium:
        baseStyle = AppTypography.buttonMedium(context);
        break;
      case PremiumButtonSize.large:
        baseStyle = AppTypography.buttonLarge(context);
        break;
    }
    return baseStyle.copyWith(color: _getForegroundColor());
  }
  
  List<BoxShadow> _getShadow() {
    if (!_isInteractive) return [];
    
    switch (style) {
      case PremiumButtonStyle.primary:
        return AppTheme.buttonShadow;
      case PremiumButtonStyle.secondary:
        return AppTheme.lightShadow;
      case PremiumButtonStyle.outline:
        return AppTheme.lightShadow;
    }
  }
  
  BorderSide? _getBorder() {
    switch (style) {
      case PremiumButtonStyle.primary:
      case PremiumButtonStyle.secondary:
        return null;
      case PremiumButtonStyle.outline:
        return BorderSide(
          color: _isInteractive ? AppColors.primary : AppColors.borderError,
          width: 2,
        );
    }
  }
  
  void _handleTap() {
    if (_isInteractive) {
      HapticFeedback.mediumImpact();
      onPressed?.call();
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: _getHeight(context),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
        boxShadow: _getShadow(),
      ),
      child: ElevatedButton(
        onPressed: _isInteractive ? _handleTap : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _getBackgroundColor(),
          foregroundColor: _getForegroundColor(),
          side: _getBorder(),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
          ),
          elevation: 0,
          shadowColor: AppColors.transparent,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(_getForegroundColor()),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      text,
                      style: _getTextStyle(context),
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

enum PremiumButtonStyle {
  primary,
  secondary,
  outline,
}

enum PremiumButtonSize {
  small,
  medium,
  large,
}