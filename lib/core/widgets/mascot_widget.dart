import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Reusable mascot widget that displays the Gas Buddy mascot consistently across screens
class MascotWidget extends StatelessWidget {
  final String? customAssetPath;
  final double? width;
  final double? height;
  final double maxWidth;
  final double maxHeight;
  final IconData fallbackIcon;
  final double fallbackIconSize;
  final bool showShadow;
  final VoidCallback? onTap;
  
  const MascotWidget({
    super.key,
    this.customAssetPath,
    this.width,
    this.height,
    this.maxWidth = 180,
    this.maxHeight = 180,
    this.fallbackIcon = Icons.propane_tank,
    this.fallbackIconSize = 50,
    this.showShadow = true,
    this.onTap,
  });
  
  /// Factory constructor for the main Gas Buddy mascot
  factory MascotWidget.gasBuddy({
    double maxWidth = 120,
    double maxHeight = 120,
    bool showShadow = true,
    VoidCallback? onTap,
  }) {
    return MascotWidget(
      customAssetPath: AppConstants.mascotPath,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      showShadow: showShadow,
      onTap: onTap,
    );
  }
  
  /// Factory constructor for sign up screen
  factory MascotWidget.signUp({
    double maxWidth = 180,
    double maxHeight = 180,
    bool showShadow = true,
  }) {
    return MascotWidget(
      customAssetPath: AppConstants.signUpMascotPath,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      showShadow: showShadow,
    );
  }
  
  /// Factory constructor for OTP screen
  factory MascotWidget.otp({
    double maxWidth = 140,
    double maxHeight = 140,
    bool showShadow = true,
  }) {
    return MascotWidget(
      customAssetPath: AppConstants.otpMascotPath,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      showShadow: showShadow,
    );
  }
  
  String get _assetPath => customAssetPath ?? AppConstants.mascotPath;
  
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final responsiveWidth = screenWidth * 0.3;
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        constraints: BoxConstraints(
          maxWidth: maxWidth.clamp(0, responsiveWidth),
          maxHeight: maxHeight,
        ),
        decoration: showShadow ? BoxDecoration(
          boxShadow: AppTheme.mediumShadow,
          borderRadius: BorderRadius.circular(60),
        ) : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(60),
          child: Image.asset(
            _assetPath,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return _buildFallback();
            },
          ),
        ),
      ),
    );
  }
  
  Widget _buildFallback() {
    return Container(
      width: maxWidth,
      height: maxHeight,
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.1),
        shape: BoxShape.circle,
        boxShadow: showShadow ? AppTheme.lightShadow : null,
      ),
      child: Icon(
        fallbackIcon,
        color: AppColors.primary,
        size: fallbackIconSize,
      ),
    );
  }
}