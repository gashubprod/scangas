import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import '../config/api_config.dart';
import 'api_service.dart';
import 'firebase_service.dart';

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
  static const String _phoneKey = 'stored_phone';
  static const String _nameKey = 'stored_name';

  /// Get current auth token
  String? get authToken => _apiService.authToken;

  /// Register a new customer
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
          'tenant_id': '00000000-0000-0000-0000-000000000001', // Default vendor ID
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

      final authResponse = AuthResponse.fromJson(response);

      // Store auth token if verification successful
      if (authResponse.token != null) {
        await _apiService.setAuthToken(authResponse.token!);

        // Store refresh token if available
        if (authResponse.refreshToken != null) {
          await _apiService.setRefreshToken(authResponse.refreshToken!);
        }

        // Store phone number for automatic re-login
        await storePhoneNumber(
          phoneNumber,
          name: authResponse.user?.name,
        );
      }

      // Store user data if available
      if (authResponse.user != null) {
        _currentUser = authResponse.user;
        await _saveUserToStorage(authResponse.user!);
      }

      // Initialize Firebase notifications after successful authentication
      try {
        await FirebaseService().initialize();
      } catch (e) {
        print('⚠️ Firebase initialization failed (non-blocking): $e');
      }

      return authResponse;
    } catch (e) {
      if (e is ApiException) {
        rethrow;
      }

      // Convert non-API exceptions to ApiException for consistent error handling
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
          'phone': phoneNumber,  // Fixed: API expects 'phone' not 'phone_number'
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
        // JWT decode failed, continue to API call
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
      // If API fails, return user from JWT if available
      return _currentUser;
    }
  }

  /// Extract user information from JWT token
  User? _getUserFromJWT(String token) {
    try {
      Map<String, dynamic> decodedToken = JwtDecoder.decode(token);

      // Extract user info from JWT payload
      final userId = decodedToken['user_id'] ?? decodedToken['sub'];
      final phone = decodedToken['phone'];
      final name = decodedToken['name'];

      if (userId != null && phone != null) {
        return User(
          id: userId.toString(),
          name: name ?? _formatPhoneForDisplay(phone),
          phoneNumber: phone,
          email: null,
          createdAt: null,
          updatedAt: null,
        );
      }
    } catch (e) {
      // JWT decode failed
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

  /// Store phone number for silent re-authentication
  Future<void> storePhoneNumber(String phone, {String? name}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_phoneKey, phone);
      if (name != null) {
        await prefs.setString(_nameKey, name);
      }
    } catch (e) {
      // Ignore errors
    }
  }

  /// Get stored phone number
  Future<String?> getStoredPhone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_phoneKey);
    } catch (e) {
      return null;
    }
  }

  /// Get stored name
  Future<String?> getStoredName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_nameKey);
    } catch (e) {
      return null;
    }
  }

  /// Silent re-authentication using stored phone (for dev mode with debug_otp)
  /// This is called automatically when refresh token expires
  Future<bool> silentReAuthenticate() async {
    try {
      final storedPhone = await getStoredPhone();
      if (storedPhone == null) {
        print('🔑 No stored phone for silent re-auth');
        return false;
      }

      print('🔑 Attempting silent re-authentication for $storedPhone');

      // Step 1: Call login to get OTP sent (in dev mode, debug_otp is returned)
      final loginResponse = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.loginEndpoint),
        {'phone': storedPhone},
        requiresAuth: false,
      );

      // Check if we got tokens directly (some login flows return tokens immediately)
      if (loginResponse['access_token'] != null) {
        await _apiService.setAuthToken(loginResponse['access_token']);
        if (loginResponse['refresh_token'] != null) {
          await _apiService.setRefreshToken(loginResponse['refresh_token']);
        }
        print('🔑 Silent re-auth successful (direct token)');
        return true;
      }

      // Check for debug_otp in response (dev mode)
      final debugOtp = loginResponse['debug_otp']?.toString() ??
                       loginResponse['otp']?.toString();

      if (debugOtp != null && debugOtp.isNotEmpty) {
        print('🔑 Got debug OTP, auto-verifying...');

        // Step 2: Auto-verify with debug OTP
        final verifyResponse = await _apiService.post(
          ApiConfig.getAuthUrl(ApiConfig.verifyOtpEndpoint),
          {
            'phone': storedPhone,
            'otp': debugOtp,
          },
          requiresAuth: false,
        );

        // Extract tokens from verify response
        final data = verifyResponse['data'] is Map<String, dynamic>
            ? verifyResponse['data'] as Map<String, dynamic>
            : null;
        final accessToken = data?['access_token']?.toString() ??
                           verifyResponse['access_token']?.toString();
        final refreshToken = data?['refresh_token']?.toString() ??
                            verifyResponse['refresh_token']?.toString();

        if (accessToken != null) {
          await _apiService.setAuthToken(accessToken);
          if (refreshToken != null) {
            await _apiService.setRefreshToken(refreshToken);
          }
          print('🔑 Silent re-auth successful via OTP verification');
          return true;
        }
      }

      print('🔑 Silent re-auth failed - no debug_otp available');
      return false;
    } catch (e) {
      print('🔑 Silent re-auth error: $e');
      return false;
    }
  }

  /// Ensure we have a valid token, attempting silent re-auth if needed
  Future<bool> ensureValidToken() async {
    // Check if we already have a valid token
    if (_apiService.hasValidToken) {
      return true;
    }

    // Try to refresh using refresh token
    if (_apiService.refreshToken != null) {
      try {
        await refreshToken(_apiService.refreshToken!);
        return true;
      } catch (e) {
        print('🔑 Refresh token failed, trying silent re-auth...');
      }
    }

    // Try silent re-authentication
    return await silentReAuthenticate();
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