import 'package:flutter/foundation.dart';
import '../core/services/auth_service.dart';
import '../core/services/api_service.dart';

/// Provider for managing authentication state
/// Uses ChangeNotifier for state management following Flutter best practices
class AuthProvider with ChangeNotifier {
  final AuthService _authService;

  User? _currentUser;
  bool _isLoading = false;
  String? _error;
  bool _isAuthenticated = false;

  AuthProvider({AuthService? authService})
      : _authService = authService ?? AuthService();

  // Getters
  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _isAuthenticated;
  String? get authToken => _authService.authToken;

  /// Initialize authentication state on app startup
  Future<void> initialize() async {
    _setLoading(true);
    try {
      _isAuthenticated = _authService.isAuthenticated;
      if (_isAuthenticated) {
        await loadCurrentUser();
      }
    } catch (e) {
      _setError('Failed to initialize authentication');
      if (kDebugMode) {
        print('Auth initialization error: $e');
      }
    } finally {
      _setLoading(false);
    }
  }

  /// Register a new user
  Future<AuthResponse> register({
    required String name,
    required String phoneNumber,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final response = await _authService.register(
        name: name,
        phoneNumber: phoneNumber,
      );

      if (response.success && response.user != null) {
        _currentUser = response.user;
        _isAuthenticated = true;
      }

      return response;
    } on ApiException catch (e) {
      _setError(e.message);
      rethrow;
    } catch (e) {
      _setError('Registration failed. Please try again.');
      throw ApiException('Registration failed. Please try again.');
    } finally {
      _setLoading(false);
    }
  }

  /// Verify OTP code
  Future<AuthResponse> verifyOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final response = await _authService.verifyOtp(
        phoneNumber: phoneNumber,
        otpCode: otpCode,
      );

      if (response.success && response.token != null) {
        _currentUser = response.user;
        _isAuthenticated = true;
      }

      return response;
    } on ApiException catch (e) {
      _setError(e.message);
      rethrow;
    } catch (e) {
      _setError('OTP verification failed. Please try again.');
      throw ApiException('OTP verification failed. Please try again.');
    } finally {
      _setLoading(false);
    }
  }

  /// Load current user profile
  Future<void> loadCurrentUser() async {
    if (!_isAuthenticated) return;

    try {
      final user = await _authService.getCurrentUser();
      if (user != null) {
        _currentUser = user;
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Failed to load user: $e');
      }
      // Don't throw error - gracefully handle missing user data
    }
  }

  /// Logout user
  Future<void> logout() async {
    _setLoading(true);
    try {
      await _authService.logout();
      _currentUser = null;
      _isAuthenticated = false;
      _clearError();
    } catch (e) {
      _setError('Logout failed');
      if (kDebugMode) {
        print('Logout error: $e');
      }
    } finally {
      _setLoading(false);
    }
  }

  /// Refresh authentication token
  Future<void> refreshToken(String refreshToken) async {
    try {
      final response = await _authService.refreshToken(refreshToken);
      if (response.success && response.token != null) {
        _isAuthenticated = true;
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Token refresh error: $e');
      }
      // If refresh fails, logout user
      await logout();
    }
  }

  // Private helper methods
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _error = message;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}
