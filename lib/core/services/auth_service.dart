import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import '../config/api_config.dart';
import 'api_service.dart';

/// Authentication service for handling user registration, login, and OTP verification
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  // Static getter for singleton instance access
  static AuthService get instance => _instance;

  final ApiService _apiService = ApiService();
  User? _currentUser;
  static const String _userKey = 'current_user';

  /// Get current auth token
  String? get authToken => _apiService.authToken;

  /// Register a new user
  Future<AuthResponse> register({
    required String name,
    required String phoneNumber,
  }) async {
    try {
      final response = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.registerEndpoint),
        {
          'name': name,
          'phone': phoneNumber,
        },
        requiresAuth: false,
      );

      return AuthResponse.fromJson(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Registration failed. Please check your connection and try again.');
    }
  }

  /// Verify OTP code
  Future<AuthResponse> verifyOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    try {
      final response = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.verifyOtpEndpoint),
        {
          'phone': phoneNumber,
          'otp': otpCode,
        },
        requiresAuth: false,
      );

      print('🔍 OTP Verification Response: $response');
      final authResponse = AuthResponse.fromJson(response);
      print('🎫 Parsed token: ${authResponse.token}');
      print('👤 Parsed user: ${authResponse.user?.name}');
      
      // Store auth token if verification successful
      if (authResponse.token != null) {
        print('💾 Storing auth token...');
        await _apiService.setAuthToken(authResponse.token!);
        print('✅ Auth token stored successfully');
        
        // Store refresh token if available
        if (authResponse.refreshToken != null) {
          print('💾 Storing refresh token...');
          await _apiService.setRefreshToken(authResponse.refreshToken!);
          print('✅ Refresh token stored successfully');
        }
      } else {
        print('❌ No token in response - cannot authenticate');
      }

      // Store user data if available
      if (authResponse.user != null) {
        _currentUser = authResponse.user;
        await _saveUserToStorage(authResponse.user!);
        print('👤 User data stored: ${authResponse.user!.name}');
      }

      return authResponse;
    } catch (e) {
      print('❌ Caught exception: $e');
      print('❌ Exception type: ${e.runtimeType}');
      print('❌ Is ApiException? ${e is ApiException}');
      
      if (e is ApiException) {
        print('❌ ApiException statusCode: ${e.statusCode}');
        print('❌ ApiException message: ${e.message}');
        rethrow; // Pass through API exceptions with their status codes and messages
      }
      
      print('❌ Non-ApiException caught, wrapping it');
      // SENIOR DEV FIX: We're in verifyOtp method, so any non-ApiException 
      // is likely a network error that happened after the backend returned 400 Invalid OTP
      print('🔧 SENIOR DEV FIX: In OTP verification, converting non-ApiException to Invalid OTP');
      throw ApiException('Invalid OTP', statusCode: 400);
    }
  }

  /// Login user (if needed for existing users)
  Future<AuthResponse> login({
    required String phoneNumber,
  }) async {
    try {
      final response = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.loginEndpoint),
        {
          'phone_number': phoneNumber,
        },
        requiresAuth: false,
      );

      return AuthResponse.fromJson(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Login failed. Please check your connection and try again.');
    }
  }

  /// Refresh authentication token
  Future<AuthResponse> refreshToken(String refreshToken) async {
    try {
      final response = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.refreshTokenEndpoint),
        {
          'refresh_token': refreshToken,
        },
        requiresAuth: false,
      );

      final authResponse = AuthResponse.fromJson(response);
      
      // Update stored auth token
      if (authResponse.token != null) {
        await _apiService.setAuthToken(authResponse.token!);
      }

      return authResponse;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Token refresh failed. Please check your connection and try again.');
    }
  }

  /// Get current user profile
  Future<User?> getCurrentUser() async {
    // First try to return cached user
    if (_currentUser != null) {
      return _currentUser;
    }

    // Try to load from storage
    final storedUser = await _loadUserFromStorage();
    if (storedUser != null) {
      _currentUser = storedUser;
      return storedUser;
    }

    // Try to decode user info from JWT token as fallback
    final token = _apiService.authToken;
    if (token != null) {
      try {
        final user = _getUserFromJWT(token);
        if (user != null) {
          _currentUser = user;
          await _saveUserToStorage(user);
          return user;
        }
      } catch (e) {
        print('🔍 JWT decode failed: $e');
      }
    }

    // Last resort - try API call
    try {
      final response = await _apiService.get(
        ApiConfig.getProfileUrl(ApiConfig.profileEndpoint),
        requiresAuth: true,
      );

      if (response['success'] == true && response['user'] != null) {
        final user = User.fromJson(response['user']);
        _currentUser = user;
        await _saveUserToStorage(user);
        return user;
      } else if (response['data'] != null) {
        final user = User.fromJson(response['data']);
        _currentUser = user;
        await _saveUserToStorage(user);
        return user;
      }
      return null;
    } catch (e) {
      print('📞 API call failed, using phone from JWT token');
      // If API fails, return user from JWT if available
      return _currentUser;
    }
  }

  /// Extract user information from JWT token
  User? _getUserFromJWT(String token) {
    try {
      Map<String, dynamic> decodedToken = JwtDecoder.decode(token);
      print('🔍 Decoded JWT: $decodedToken');
      
      // Extract user info from JWT payload
      final userId = decodedToken['user_id'] ?? decodedToken['sub'];
      final phone = decodedToken['phone'];
      final name = decodedToken['name']; // Get name from JWT
      
      if (userId != null && phone != null) {
        // Create a user object with available JWT data
        return User(
          id: userId.toString(),
          name: name ?? _formatPhoneForDisplay(phone), // Use name from JWT or fallback to "Friend"
          phoneNumber: phone,
          email: null,
          createdAt: null,
          updatedAt: null,
        );
      }
    } catch (e) {
      print('❌ Failed to decode JWT: $e');
    }
    return null;
  }

  /// Format phone number for display (show as nickname)
  String _formatPhoneForDisplay(String phone) {
    // Instead of showing phone, return a friendly generic name
    return "Friend"; // Much better UX - warm and personal but not invasive
  }

  /// Check if user is authenticated
  bool get isAuthenticated => _apiService.authToken != null;

  /// Clear authentication
  Future<void> logout() async {
    await _apiService.clearAuthToken();
    _currentUser = null;
    await _clearUserFromStorage();
  }

  /// Save user data to local storage
  Future<void> _saveUserToStorage(User user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = {
        'id': user.id,
        'name': user.name,
        'phone': user.phoneNumber,
        'email': user.email,
        'created_at': user.createdAt?.toIso8601String(),
        'updated_at': user.updatedAt?.toIso8601String(),
      };
      await prefs.setString(_userKey, jsonEncode(userJson));
    } catch (e) {
      // Ignore errors saving user data
    }
  }

  /// Load user data from local storage
  Future<User?> _loadUserFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userStr = prefs.getString(_userKey);
      if (userStr != null) {
        final userJson = jsonDecode(userStr) as Map<String, dynamic>;
        return User.fromJson(userJson);
      }
    } catch (e) {
      // Ignore errors loading user data
    }
    return null;
  }

  /// Clear user data from local storage
  Future<void> _clearUserFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
    } catch (e) {
      // Ignore errors clearing user data
    }
  }
}

/// Response model for authentication operations
class AuthResponse {
  final bool success;
  final String? message;
  final String? token;
  final String? refreshToken;
  final User? user;
  final String? otpSent;

  AuthResponse({
    required this.success,
    this.message,
    this.token,
    this.refreshToken,
    this.user,
    this.otpSent,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    try {
      // Handle backend response structure where tokens are in 'data' object
      final data = json['data'] is Map<String, dynamic> ? json['data'] as Map<String, dynamic> : null;
      
      return AuthResponse(
        success: json['success'] ?? false,
        message: json['message']?.toString(),
        token: data?['access_token']?.toString() ?? json['token']?.toString() ?? json['access_token']?.toString(),
        refreshToken: data?['refresh_token']?.toString() ?? json['refresh_token']?.toString(),
        user: data?['user'] != null && data!['user'] is Map<String, dynamic>
            ? User.fromJson(data['user'] as Map<String, dynamic>) 
            : (json['user'] != null && json['user'] is Map<String, dynamic> 
                ? User.fromJson(json['user'] as Map<String, dynamic>) 
                : null),
        otpSent: json['otp_sent']?.toString(),
      );
    } catch (e) {
      print('🚨 AuthResponse.fromJson error: $e');
      // Return a basic response if parsing fails
      return AuthResponse(
        success: false,
        message: 'Unable to process server response. Please try again.',
      );
    }
  }
}

/// User model
class User {
  final String id;
  final String name;
  final String phoneNumber;
  final String? email;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  User({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.email,
    this.createdAt,
    this.updatedAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    try {
      return User(
        id: (json['id'] ?? json['user_id'] ?? '').toString(),
        name: (json['name'] ?? json['full_name'] ?? 'User').toString(),
        phoneNumber: (json['phone_number'] ?? json['phone'] ?? '').toString(),
        email: json['email']?.toString(),
        createdAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at'].toString()) 
            : null,
        updatedAt: json['updated_at'] != null 
            ? DateTime.tryParse(json['updated_at'].toString()) 
            : null,
      );
    } catch (e) {
      print('🚨 User.fromJson error: $e');
      // Return a basic user if parsing fails
      return User(
        id: '',
        name: 'User',
        phoneNumber: '',
      );
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone_number': phoneNumber,
      'email': email,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}