import '../constants/app_constants.dart';

/// Centralized validation utilities for form inputs
class Validators {
  // Private constructor to prevent instantiation
  Validators._();
  
  /// Validates nickname input
  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your nickname';
    }
    
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return 'Nickname must be at least 2 characters';
    }
    
    if (trimmed.length > 30) {
      return 'Nickname must be less than 30 characters';
    }
    
    // Allow letters, numbers, spaces, and common special characters for nicknames
    if (!RegExp(r'^[a-zA-Z0-9\s._-]+$').hasMatch(trimmed)) {
      return 'Please use only letters, numbers, and common symbols';
    }
    
    // Check if nickname has at least one letter or number
    if (!RegExp(r'[a-zA-Z0-9]').hasMatch(trimmed)) {
      return 'Nickname must contain at least one letter or number';
    }
    
    return null;
  }
  
  /// Validates Uganda phone number input (07X XXX XXXX format)
  static String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your phone number';
    }
    
    // Remove spaces and get digits only
    final digitsOnly = value.trim().replaceAll(RegExp(r'[^\d]'), '');
    
    if (digitsOnly.length < 10) {
      return 'Please enter a complete phone number';
    }
    
    if (digitsOnly.length > 10) {
      return 'Phone number is too long';
    }
    
    // Check if it starts with 07
    if (!digitsOnly.startsWith('07')) {
      return 'Phone number must start with 07';
    }
    
    // Check if the third digit is valid (070-079)
    final thirdDigit = digitsOnly.substring(2, 3);
    if (!['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'].contains(thirdDigit)) {
      return 'Please enter a valid phone number';
    }
    
    return null;
  }
  
  /// Validates OTP input
  static String? validateOtp(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter the OTP code';
    }
    
    final trimmed = value.trim().replaceAll(' ', '');
    
    if (trimmed.length != AppConstants.otpLength) {
      return 'Please enter all ${AppConstants.otpLength} digits';
    }
    
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'OTP should only contain numbers';
    }
    
    return null;
  }
  
  /// Validates address input
  static String? validateAddress(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter a delivery address';
    }
    
    final trimmed = value.trim();
    if (trimmed.length < 5) {
      return 'Address must be at least 5 characters';
    }
    
    if (trimmed.length > 200) {
      return 'Address must be less than 200 characters';
    }
    
    return null;
  }
  
  /// Validates notes input (optional field)
  static String? validateNotes(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Notes are optional
    }
    
    final trimmed = value.trim();
    if (trimmed.length > 200) {
      return 'Notes must be less than 200 characters';
    }
    
    return null;
  }
  
  /// General purpose text validator with custom rules
  static String? validateText(
    String? value, {
    required String fieldName,
    int minLength = 1,
    int maxLength = 100,
    bool isRequired = true,
    String? pattern,
    String? patternErrorMessage,
  }) {
    if (!isRequired && (value == null || value.trim().isEmpty)) {
      return null;
    }
    
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $fieldName';
    }
    
    final trimmed = value.trim();
    
    if (trimmed.length < minLength) {
      return '$fieldName must be at least $minLength characters';
    }
    
    if (trimmed.length > maxLength) {
      return '$fieldName must be less than $maxLength characters';
    }
    
    if (pattern != null && !RegExp(pattern).hasMatch(trimmed)) {
      return patternErrorMessage ?? 'Please enter a valid $fieldName';
    }
    
    return null;
  }
  
  /// Validates if a string is a valid email format
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter an email address';
    }
    
    const emailPattern = r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$';
    if (!RegExp(emailPattern).hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    
    return null;
  }
  
  /// Combines multiple validators
  static String? Function(String?) combine(
    List<String? Function(String?)> validators,
  ) {
    return (String? value) {
      for (final validator in validators) {
        final result = validator(value);
        if (result != null) return result;
      }
      return null;
    };
  }
}