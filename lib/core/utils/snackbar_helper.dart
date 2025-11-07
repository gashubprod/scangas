import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Centralized helper for showing consistent snackbars throughout the app
class SnackBarHelper {
  // Private constructor to prevent instantiation
  SnackBarHelper._();
  
  /// Shows a success snackbar
  static void showSuccess(
    BuildContext context,
    String message, {
    Duration? duration,
    SnackBarAction? action,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.universalSuccess,
      duration: duration,
      action: action,
    );
  }
  
  /// Shows an error snackbar
  static void showError(
    BuildContext context,
    String message, {
    Duration? duration,
    SnackBarAction? action,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.universalError,
      duration: duration,
      action: action,
    );
  }
  
  /// Shows an info snackbar
  static void showInfo(
    BuildContext context,
    String message, {
    Duration? duration,
    SnackBarAction? action,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.universalInfo,
      duration: duration,
      action: action,
    );
  }
  
  /// Shows a warning snackbar
  static void showWarning(
    BuildContext context,
    String message, {
    Duration? duration,
    SnackBarAction? action,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.universalError,
      duration: duration,
      action: action,
    );
  }
  
  /// Shows a default snackbar with primary color
  static void showDefault(
    BuildContext context,
    String message, {
    Duration? duration,
    SnackBarAction? action,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.primary,
      duration: duration,
      action: action,
    );
  }
  
  /// Shows a custom snackbar with specified background color
  static void showCustom(
    BuildContext context,
    String message, {
    required Color backgroundColor,
    Color? textColor,
    Duration? duration,
    SnackBarAction? action,
    IconData? icon,
  }) {
    _showSnackBar(
      context,
      message,
      backgroundColor: backgroundColor,
      textColor: textColor,
      duration: duration,
      action: action,
      icon: icon,
    );
  }
  
  static void _showSnackBar(
    BuildContext context,
    String message, {
    required Color backgroundColor,
    Color? textColor,
    Duration? duration,
    SnackBarAction? action,
    IconData? icon,
  }) {
    // Clear any existing snackbar
    ScaffoldMessenger.of(context).clearSnackBars();
    
    final snackBar = SnackBar(
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              color: textColor ?? AppColors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodyMedium(context).copyWith(
                color: textColor ?? AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: backgroundColor,
      duration: duration ?? const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.all(16),
      action: action,
    );
    
    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }
  
  /// Creates a retry action for snackbars
  static SnackBarAction createRetryAction(
    VoidCallback onRetry, {
    String label = 'Retry',
  }) {
    return SnackBarAction(
      label: label,
      textColor: AppColors.white,
      onPressed: onRetry,
    );
  }
  
  /// Creates a dismiss action for snackbars
  static SnackBarAction createDismissAction({
    String label = 'Dismiss',
  }) {
    return SnackBarAction(
      label: label,
      textColor: AppColors.white,
      onPressed: () {}, // Will automatically dismiss
    );
  }
  
  /// Shows a loading snackbar that can be dismissed programmatically
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showLoading(
    BuildContext context,
    String message, {
    Duration? duration,
  }) {
    return ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: AppTypography.bodyMedium(context).copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.primary,
        duration: duration ?? const Duration(hours: 1), // Very long duration for loading
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}