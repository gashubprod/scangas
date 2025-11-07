import 'package:flutter/material.dart';
import 'snackbar_helper.dart';

/// Centralized error handling system for the application
class ErrorHandler {
  // Private constructor to prevent instantiation
  ErrorHandler._();
  
  /// Handle and display generic errors
  static void handleError(
    BuildContext context,
    dynamic error, {
    String? customMessage,
    bool showToUser = true,
  }) {
    final message = customMessage ?? _getErrorMessage(error);
    
    // Log error for debugging
    debugPrint('Error: $error');
    
    if (showToUser && context.mounted) {
      SnackBarHelper.showError(context, message);
    }
  }
  
  /// Handle validation errors
  static void handleValidationError(
    BuildContext context,
    String message,
  ) {
    if (context.mounted) {
      SnackBarHelper.showWarning(context, message);
    }
  }
  
  /// Handle network errors
  static void handleNetworkError(
    BuildContext context,
    dynamic error, {
    VoidCallback? onRetry,
  }) {
    final message = _getNetworkErrorMessage(error);
    
    if (context.mounted) {
      SnackBarHelper.showError(
        context,
        message,
        action: onRetry != null 
            ? SnackBarHelper.createRetryAction(onRetry)
            : null,
      );
    }
  }
  
  /// Handle authentication errors
  static void handleAuthError(
    BuildContext context,
    dynamic error,
  ) {
    final message = _getAuthErrorMessage(error);
    
    if (context.mounted) {
      SnackBarHelper.showError(context, message);
    }
  }
  
  /// Handle permission errors
  static void handlePermissionError(
    BuildContext context,
    String permission, {
    VoidCallback? onOpenSettings,
  }) {
    final message = 'Permission denied: $permission is required to continue.';
    
    if (context.mounted) {
      SnackBarHelper.showWarning(
        context,
        message,
        action: onOpenSettings != null
            ? SnackBarAction(
                label: 'Settings',
                textColor: Colors.white,
                onPressed: onOpenSettings,
              )
            : null,
      );
    }
  }
  
  /// Show success message
  static void showSuccess(
    BuildContext context,
    String message,
  ) {
    if (context.mounted) {
      SnackBarHelper.showSuccess(context, message);
    }
  }
  
  /// Show error message
  static void showError(
    BuildContext context,
    String message,
  ) {
    if (context.mounted) {
      SnackBarHelper.showError(context, message);
    }
  }
  
  /// Show info message
  static void showInfo(
    BuildContext context,
    String message,
  ) {
    if (context.mounted) {
      SnackBarHelper.showInfo(context, message);
    }
  }
  
  /// Show loading state
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showLoading(
    BuildContext context,
    String message,
  ) {
    if (context.mounted) {
      return SnackBarHelper.showLoading(context, message);
    }
    return null;
  }
  
  /// Handle form validation errors
  static String? getFormErrorMessage(Map<String, String> errors) {
    if (errors.isEmpty) return null;
    
    // Return the first error message
    return errors.values.first;
  }
  
  /// Handle unexpected errors gracefully
  static void handleUnexpectedError(
    BuildContext context,
    dynamic error,
    StackTrace? stackTrace,
  ) {
    // Log detailed error information
    debugPrint('Unexpected Error: $error');
    if (stackTrace != null) {
      debugPrint('Stack Trace: $stackTrace');
    }
    
    if (context.mounted) {
      SnackBarHelper.showError(
        context,
        'Something went wrong. Please try again.',
      );
    }
  }
  
  /// Convert error to user-friendly message
  static String _getErrorMessage(dynamic error) {
    if (error == null) return 'Unknown error occurred';
    
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('network') || errorString.contains('connection')) {
      return 'Network connection error. Please check your internet connection.';
    }
    
    if (errorString.contains('timeout')) {
      return 'Request timed out. Please try again.';
    }
    
    if (errorString.contains('format') || errorString.contains('parsing')) {
      return 'Invalid data format. Please try again.';
    }
    
    if (errorString.contains('permission')) {
      return 'Permission denied. Please check your permissions.';
    }
    
    // Default generic message
    return 'Something went wrong. Please try again.';
  }
  
  /// Get network-specific error messages
  static String _getNetworkErrorMessage(dynamic error) {
    if (error == null) return 'Network error occurred';
    
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('no internet') || 
        errorString.contains('offline') ||
        errorString.contains('network unreachable')) {
      return 'No internet connection. Please check your network settings.';
    }
    
    if (errorString.contains('timeout')) {
      return 'Connection timed out. Please try again.';
    }
    
    if (errorString.contains('server') || errorString.contains('5')) {
      return 'Server error. Please try again later.';
    }
    
    if (errorString.contains('404') || errorString.contains('not found')) {
      return 'Service not found. Please try again later.';
    }
    
    return 'Network error. Please check your connection and try again.';
  }
  
  /// Get authentication-specific error messages
  static String _getAuthErrorMessage(dynamic error) {
    if (error == null) return 'Authentication error occurred';
    
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('invalid') || errorString.contains('wrong')) {
      return 'Invalid credentials. Please check and try again.';
    }
    
    if (errorString.contains('expired') || errorString.contains('timeout')) {
      return 'Session expired. Please sign in again.';
    }
    
    if (errorString.contains('unauthorized') || errorString.contains('403')) {
      return 'Access denied. Please check your permissions.';
    }
    
    return 'Authentication failed. Please try again.';
  }
  
  /// Exception types for better error classification
  static bool isNetworkError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('socket') ||
           errorString.contains('network') ||
           errorString.contains('connection') ||
           errorString.contains('timeout') ||
           errorString.contains('unreachable');
  }
  
  static bool isAuthError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('unauthorized') ||
           errorString.contains('authentication') ||
           errorString.contains('token') ||
           errorString.contains('expired') ||
           errorString.contains('403') ||
           errorString.contains('401');
  }
  
  static bool isValidationError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('validation') ||
           errorString.contains('invalid') ||
           errorString.contains('required') ||
           errorString.contains('format');
  }
}