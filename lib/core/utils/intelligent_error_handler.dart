import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'snackbar_helper.dart';

/// Intelligent error handler that uses psychology-based UX design
/// and distinguishes between user errors vs system errors
class IntelligentErrorHandler {
  IntelligentErrorHandler._();

  /// Main error analysis and display method
  static void handleError(
    BuildContext context,
    dynamic error, {
    ErrorContext? errorContext,
    VoidCallback? onRetry,
  }) {
    if (!context.mounted) return;

    final analysis = _analyzeError(error, errorContext);
    _displayError(context, analysis, onRetry);
  }

  /// Analyze error and classify it
  static ErrorAnalysis _analyzeError(dynamic error, ErrorContext? context) {
    print('🔍 _analyzeError received: ${error.runtimeType} - "$error"');
    
    // Handle API exceptions
    if (error is ApiException) {
      print('🔍 It IS an ApiException with statusCode: ${error.statusCode}');
      return _analyzeApiError(error, context);
    }

    // Handle string errors
    if (error is String) {
      print('🔍 It IS a String error');
      return _analyzeStringError(error, context);
    }

    // Handle generic exceptions
    print('🔍 It IS a generic exception');
    return _analyzeGenericError(error, context);
  }

  /// Analyze API exceptions specifically
  static ErrorAnalysis _analyzeApiError(ApiException error, ErrorContext? context) {
    final statusCode = error.statusCode;
    final message = error.message.toLowerCase();

    // SENIOR DEV FIX: Handle missing status codes by analyzing message content  
    if (statusCode == null && context == ErrorContext.otpVerification) {
      print('🔧 ULTIMATE FIX: OTP verification with null status code detected');
      // In OTP verification context, any error is likely an Invalid OTP
      // Convert generic network errors to user-friendly OTP validation errors
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "🎯 Almost there! That code doesn't match. Double-check and try again 🤔",
        technicalMessage: message,
        color: AppColors.universalError,
        icon: Icons.edit,
        isUserFault: true,
        encouragement: "You've got this! 💪 😤",
      );
    }

    // User-side errors (4xx)
    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      return _classifyUserError(statusCode, message, context);
    }

    // Server-side errors (5xx)
    if (statusCode != null && statusCode >= 500) {
      return ErrorAnalysis(
        type: ErrorType.serverError,
        severity: ErrorSeverity.medium,
        userMessage: "🛠️ Our servers are taking a quick break. We're on it! 😅",
        technicalMessage: error.message,
        color: AppColors.universalError,
        icon: Icons.engineering,
        isUserFault: false,
      );
    }

    // Enhanced: Analyze error messages even without status codes
    if (statusCode == null) {
      // Check if it's actually a validation error disguised as a network error
      if (context == ErrorContext.otpVerification && _isOtpValidationError(message)) {
        return _createOtpValidationError(message);
      }
      
      // True network/connection errors
      if (_isTrueNetworkError(message)) {
        return ErrorAnalysis(
          type: ErrorType.networkError,
          severity: ErrorSeverity.medium,
          userMessage: "📡 Connection seems wobbly. Check your internet and try again 😔",
          technicalMessage: error.message,
          color: AppColors.universalError,
          icon: Icons.wifi_off,
          isUserFault: false,
        );
      }
      
      // If we have context but no status code, assume it's a validation issue
      if (context == ErrorContext.otpVerification) {
        return _createOtpValidationError(message);
      }
    }

    return _createDefaultError(error.message);
  }

  /// Classify user errors with specific context
  static ErrorAnalysis _classifyUserError(int statusCode, String message, ErrorContext? context) {
    switch (statusCode) {
      case 400: // Bad Request
        if (context == ErrorContext.otpVerification) {
          if (message.contains('invalid') || message.contains('wrong') || message.contains('incorrect')) {
            return ErrorAnalysis(
              type: ErrorType.validationError,
              severity: ErrorSeverity.low,
              userMessage: "🎯 Almost there! That code doesn't match. Double-check and try again 🤔",
              technicalMessage: message,
              color: AppColors.universalError,
              icon: Icons.edit,
              isUserFault: true,
              encouragement: "You've got this! 💪 😤",
            );
          }
          if (message.contains('expired') || message.contains('timeout')) {
            return ErrorAnalysis(
              type: ErrorType.validationError,
              severity: ErrorSeverity.low,
              userMessage: "⏰ Your code expired. No worries - tap below to get a fresh one! 😊",
              technicalMessage: message,
              color: AppColors.universalInfo,
              icon: Icons.refresh,
              isUserFault: false,
              suggestion: "Get a new code",
            );
          }
        }
        
        return ErrorAnalysis(
          type: ErrorType.validationError,
          severity: ErrorSeverity.low,
          userMessage: "📝 Let's double-check that information and try again 🙂",
          technicalMessage: message,
          color: AppColors.universalError,
          icon: Icons.edit,
          isUserFault: true,
        );

      case 401: // Unauthorized
        return ErrorAnalysis(
          type: ErrorType.authError,
          severity: ErrorSeverity.high,
          userMessage: "🔐 Your session expired. Let's sign you in again! 😊",
          technicalMessage: message,
          color: AppColors.universalInfo,
          icon: Icons.login,
          isUserFault: false,
        );

      case 404: // Not Found
        if (context == ErrorContext.otpVerification) {
          return ErrorAnalysis(
            type: ErrorType.validationError,
            severity: ErrorSeverity.medium,
            userMessage: "⏰ This code has sailed away. Request a new one below! 😌",
            technicalMessage: message,
            color: AppColors.universalInfo,
            icon: Icons.refresh,
            isUserFault: false,
            suggestion: "Get a new code",
          );
        }
        
        return ErrorAnalysis(
          type: ErrorType.notFound,
          severity: ErrorSeverity.medium,
          userMessage: "🔍 We couldn't find what you're looking for. Try again? 🤷‍♂️",
          technicalMessage: message,
          color: AppColors.universalError,
          icon: Icons.search_off,
          isUserFault: false,
        );

      case 429: // Too Many Requests
        if (context == ErrorContext.otpVerification) {
          return ErrorAnalysis(
            type: ErrorType.rateLimitError,
            severity: ErrorSeverity.medium,
            userMessage: "⏱️ You've requested codes too quickly! Please wait 5 minutes before trying again 😅",
            technicalMessage: message,
            color: AppColors.universalInfo,
            icon: Icons.hourglass_bottom,
            isUserFault: true,
            encouragement: "Almost there! Just need to wait a bit ☕ 😌",
          );
        }
        return ErrorAnalysis(
          type: ErrorType.rateLimitError,
          severity: ErrorSeverity.medium,
          userMessage: "🐌 Slow down there, speedy! Give us a moment and try again 😄",
          technicalMessage: message,
          color: AppColors.universalInfo,
          icon: Icons.hourglass_bottom,
          isUserFault: true,
          encouragement: "Patience is a virtue! 😊",
        );

      default:
        return _createDefaultError(message);
    }
  }

  /// Analyze string errors
  static ErrorAnalysis _analyzeStringError(String error, ErrorContext? context) {
    final lowerError = error.toLowerCase();

    // Handle OTP validation errors specifically
    if (context == ErrorContext.otpVerification) {
      // Specific "Invalid OTP" from backend
      if (lowerError.contains('invalid otp')) {
        return ErrorAnalysis(
          type: ErrorType.validationError,
          severity: ErrorSeverity.low,
          userMessage: "🎯 Almost there! That code doesn't match. Double-check and try again 🤔",
          technicalMessage: error,
          color: AppColors.universalError,
          icon: Icons.edit,
          isUserFault: true,
          encouragement: "You've got this! 💪 😤",
        );
      }
      
      // OTP expired
      if (lowerError.contains('expired')) {
        return ErrorAnalysis(
          type: ErrorType.validationError,
          severity: ErrorSeverity.low,
          userMessage: "⏰ Your verification code expired. No worries - tap below to get a fresh one! 😊",
          technicalMessage: error,
          color: AppColors.universalInfo,
          icon: Icons.refresh,
          isUserFault: false,
          suggestion: "Get a new code",
        );
      }
      
      // Generic validation (empty, required, etc)
      if (lowerError.contains('required') || lowerError.contains('empty')) {
        return ErrorAnalysis(
          type: ErrorType.validationError,
          severity: ErrorSeverity.low,
          userMessage: "📝 Please enter all 6 digits to continue.",
          technicalMessage: error,
          color: AppColors.universalInfo,
          icon: Icons.edit,
          isUserFault: true,
          suggestion: "Make sure all fields are filled",
        );
      }
      
      if (lowerError.contains('length') || lowerError.contains('digits')) {
        return ErrorAnalysis(
          type: ErrorType.validationError,
          severity: ErrorSeverity.low,
          userMessage: "🔢 We need exactly 6 digits for your verification code.",
          technicalMessage: error,
          color: AppColors.universalInfo,
          icon: Icons.pin,
          isUserFault: true,
          encouragement: "You're almost there! 💪",
        );
      }
    }

    if (lowerError.contains('network') || lowerError.contains('connection')) {
      return ErrorAnalysis(
        type: ErrorType.networkError,
        severity: ErrorSeverity.medium,
        userMessage: "📡 Network hiccup detected! Check your connection and try again.",
        technicalMessage: error,
        color: AppColors.universalError,
        icon: Icons.wifi_off,
        isUserFault: false,
      );
    }

    if (lowerError.contains('phone number not found')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.medium,
        userMessage: "📞 Oops! We lost your phone number. Let's go back and start fresh.",
        technicalMessage: error,
        color: AppColors.universalInfo,
        icon: Icons.phone_missed,
        isUserFault: false,
        suggestion: "Go back and re-enter your details",
      );
    }

    return _createDefaultError(error);
  }

  /// Analyze generic errors
  static ErrorAnalysis _analyzeGenericError(dynamic error, ErrorContext? context) {
    return _createDefaultError(error.toString());
  }

  /// Create a default error analysis
  static ErrorAnalysis _createDefaultError(String message) {
    return ErrorAnalysis(
      type: ErrorType.unknown,
      severity: ErrorSeverity.medium,
      userMessage: "🤔 Something unexpected happened. Let's give that another try! 😊",
      technicalMessage: message,
      color: AppColors.universalError,
      icon: Icons.help_outline,
      isUserFault: false,
      encouragement: "Don't worry, it happens to the best of us! 🌟 😌",
    );
  }

  /// Display the error using psychology-based design
  static void _displayError(BuildContext context, ErrorAnalysis analysis, VoidCallback? onRetry) {
    final duration = _getDurationBySeverity(analysis.severity);
    
    // Clear any existing snackbars
    ScaffoldMessenger.of(context).clearSnackBars();

    // Create the snackbar content
    final snackBar = SnackBar(
      content: _buildErrorContent(context, analysis),
      backgroundColor: analysis.color,
      duration: duration,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      margin: const EdgeInsets.all(16),
      action: _buildAction(analysis, onRetry),
    );

    ScaffoldMessenger.of(context).showSnackBar(snackBar);

    // Log technical details for developers
    debugPrint('🔍 Error Analysis: ${analysis.technicalMessage}');
    debugPrint('👤 User fault: ${analysis.isUserFault}');
    debugPrint('📊 Severity: ${analysis.severity}');
  }

  /// Build error content widget
  static Widget _buildErrorContent(BuildContext context, ErrorAnalysis analysis) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              analysis.icon,
              color: Colors.white,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                analysis.userMessage,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (analysis.encouragement != null || analysis.suggestion != null) ...[
          const SizedBox(height: 8),
          if (analysis.encouragement != null)
            Text(
              analysis.encouragement!,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          if (analysis.suggestion != null)
            Text(
              analysis.suggestion!,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 14,
                fontWeight: FontWeight.w500,
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ],
    );
  }

  /// Build action button for snackbar
  static SnackBarAction? _buildAction(ErrorAnalysis analysis, VoidCallback? onRetry) {
    if (onRetry != null && !analysis.isUserFault) {
      return SnackBarAction(
        label: 'Try Again',
        textColor: Colors.white,
        onPressed: onRetry,
      );
    }
    return null;
  }

  /// Get duration based on severity
  static Duration _getDurationBySeverity(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.low:
        return const Duration(seconds: 4);
      case ErrorSeverity.medium:
        return const Duration(seconds: 6);
      case ErrorSeverity.high:
        return const Duration(seconds: 8);
    }
  }

  /// Check if error message indicates OTP validation issue
  static bool _isOtpValidationError(String message) {
    final otpErrorKeywords = [
      // Backend specific error codes and messages
      'otp has expired',
      'otp_expired',
      'invalid otp',
      'otp_invalid', 
      'invalid request format',
      'validation_failed',
      'invalid phone number format',
      'invalid_phone_format',
      'otp must be 6 digits',
      'invalid_otp_format',
      // Generic OTP error patterns  
      'otp expired',
      'otp not found',
      'wrong otp',
      'incorrect otp',
      'otp mismatch',
      'code expired',
      'code invalid',
      'verification code',
      'invalid code',
      'wrong code',
      'code not found',
      'bad request',
      'invalid input',
      'otp verification failed',
    ];
    
    return otpErrorKeywords.any((keyword) => message.contains(keyword));
  }
  
  /// Check if error message indicates true network connectivity issue
  static bool _isTrueNetworkError(String message) {
    final networkErrorKeywords = [
      'no internet connection',
      'network unreachable',
      'connection timeout',
      'socket exception',
      'dns resolution failed',
      'host unreachable',
      'unable to connect to server',
      'network error',
      'connection refused',
      'offline',
    ];
    
    return networkErrorKeywords.any((keyword) => message.contains(keyword));
  }
  
  /// Create specific OTP validation error based on backend error codes
  static ErrorAnalysis _createOtpValidationError(String message) {
    final lowerMessage = message.toLowerCase();
    
    // Backend Error Code: OTP_EXPIRED - "OTP has expired"
    if (lowerMessage.contains('otp has expired') || lowerMessage.contains('otp_expired')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "⏰ Your verification code expired. No worries - tap below to get a fresh one! 😊",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.refresh,
        isUserFault: false,
        suggestion: "Get a new code",
      );
    }
    
    // Backend Error Code: OTP_INVALID - "Invalid OTP"  
    if (lowerMessage.contains('invalid otp') || lowerMessage.contains('otp_invalid')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "🎯 Almost there! That code doesn't match. Double-check and try again 🤔",
        technicalMessage: message,
        color: AppColors.universalError,
        icon: Icons.edit,
        isUserFault: true,
        encouragement: "You've got this! 💪 😤",
      );
    }
    
    // Backend Error Code: INVALID_OTP_FORMAT - "OTP must be 6 digits"
    if (lowerMessage.contains('otp must be 6 digits') || lowerMessage.contains('invalid_otp_format')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "🔢 Please enter exactly 6 digits for your verification code 😅",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.pin,
        isUserFault: true,
        encouragement: "You're almost there! 💪 😊",
      );
    }
    
    // Backend Error Code: VALIDATION_FAILED - "Invalid request format"
    if (lowerMessage.contains('invalid request format') || lowerMessage.contains('validation_failed')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "📝 Please make sure all fields are filled in correctly 🙂",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.edit,
        isUserFault: true,
        suggestion: "Check that all fields are completed",
      );
    }
    
    // Backend Error Code: INVALID_PHONE_FORMAT - "Invalid phone number format"
    if (lowerMessage.contains('invalid phone number format') || lowerMessage.contains('invalid_phone_format')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.medium,
        userMessage: "📞 Looks like there's an issue with your phone number. Let's try again! 😇",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.phone,
        isUserFault: false,
        suggestion: "Go back and re-enter your phone number",
      );
    }
    
    // Generic "not found" cases (expired OTP)
    if (lowerMessage.contains('not found') || lowerMessage.contains('404')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.medium,
        userMessage: "⏰ This code has sailed away. Request a new one below! 😌",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.refresh,
        isUserFault: false,
        suggestion: "Get a new code",
      );
    }
    
    // Generic timeout/expired cases
    if (lowerMessage.contains('expired') || lowerMessage.contains('timeout')) {
      return ErrorAnalysis(
        type: ErrorType.validationError,
        severity: ErrorSeverity.low,
        userMessage: "⏰ Your verification code expired. No worries - tap below to get a fresh one! 😊",
        technicalMessage: message,
        color: AppColors.universalInfo,
        icon: Icons.refresh,
        isUserFault: false,
        suggestion: "Get a new code",
      );
    }
    
    // Default OTP validation error (fallback for unknown validation errors)
    return ErrorAnalysis(
      type: ErrorType.validationError,
      severity: ErrorSeverity.low,
      userMessage: "🎯 Almost there! That code doesn't match. Double-check and try again 🤔",
      technicalMessage: message,
      color: AppColors.universalError,
      icon: Icons.edit,
      isUserFault: true,
      encouragement: "You've got this! 💪 😤",
    );
  }
}

/// Error analysis result
class ErrorAnalysis {
  final ErrorType type;
  final ErrorSeverity severity;
  final String userMessage;
  final String technicalMessage;
  final Color color;
  final IconData icon;
  final bool isUserFault;
  final String? encouragement;
  final String? suggestion;

  ErrorAnalysis({
    required this.type,
    required this.severity,
    required this.userMessage,
    required this.technicalMessage,
    required this.color,
    required this.icon,
    required this.isUserFault,
    this.encouragement,
    this.suggestion,
  });
}

/// Error types
enum ErrorType {
  networkError,
  serverError,
  validationError,
  authError,
  notFound,
  rateLimitError,
  unknown,
}

/// Error severity levels
enum ErrorSeverity {
  low,
  medium,
  high,
}

/// Context for better error classification
enum ErrorContext {
  otpVerification,
  registration,
  login,
  profile,
  ordering,
  orderCreation,
  payment,
}