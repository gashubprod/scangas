import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../utils/error_handler.dart';

// Forward declaration - will be set by AuthService
typedef SilentReAuthCallback = Future<bool> Function();

/// Base API service class for making HTTP requests
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  late http.Client _client;
  String? _authToken;
  String? _refreshToken;
  bool _isRefreshingToken = false;
  int _refreshRetryCount = 0;
  static const int _maxRefreshRetries = 3;
  static const String _tokenKey = 'auth_token';
  static const String _refreshTokenKey = 'refresh_token';

  // Callback for silent re-authentication (set by AuthService)
  SilentReAuthCallback? _silentReAuthCallback;

  /// Set the silent re-auth callback (called by AuthService)
  void setSilentReAuthCallback(SilentReAuthCallback callback) {
    _silentReAuthCallback = callback;
  }

  Future<void> initialize() async {
    _client = http.Client();
    // Load stored token on initialization
    await _loadStoredToken();
  }

  Future<void> _loadStoredToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _authToken = prefs.getString(_tokenKey);
      _refreshToken = prefs.getString(_refreshTokenKey);
    } catch (e) {
      // Ignore errors loading token
      _authToken = null;
      _refreshToken = null;
    }
  }

  Future<void> setAuthToken(String token) async {
    _authToken = token;
    _refreshRetryCount = 0; // Reset retry counter on new token
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (e) {
      // Ignore errors saving token
    }
  }

  String? get authToken => _authToken;
  String? get refreshToken => _refreshToken;
  bool get hasValidToken => _authToken != null && _authToken!.isNotEmpty;

  Future<void> setRefreshToken(String token) async {
    _refreshToken = token;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_refreshTokenKey, token);
    } catch (e) {
      // Ignore errors saving token
    }
  }

  Future<void> clearAuthToken() async {
    _authToken = null;
    _refreshToken = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_refreshTokenKey);
    } catch (e) {
      // Ignore errors clearing token
    }
  }

  /// Refresh the access token if needed
  Future<void> _refreshTokenIfNeeded() async {
    if (_isRefreshingToken || _refreshToken == null) {
      return;
    }
    
    _isRefreshingToken = true;
    
    try {
      print('🔄 Refreshing token...');
      
      final response = await _client.post(
        Uri.parse('${ApiConfig.apiGatewayUrl}${ApiConfig.refreshTokenEndpoint}'),
        headers: ApiConfig.defaultHeaders,
        body: jsonEncode({'refresh_token': _refreshToken}),
      ).timeout(ApiConfig.requestTimeout);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        
        // Extract new tokens from response
        final data = responseData['data'] is Map<String, dynamic> ? responseData['data'] as Map<String, dynamic> : null;
        final newAccessToken = data?['access_token']?.toString() ?? responseData['access_token']?.toString();
        final newRefreshToken = data?['refresh_token']?.toString() ?? responseData['refresh_token']?.toString();
        
        if (newAccessToken != null) {
          print('🔄 Token refresh successful');
          await setAuthToken(newAccessToken);
          
          if (newRefreshToken != null) {
            await setRefreshToken(newRefreshToken);
          }
        } else {
          print('🔄 Token refresh response missing access_token');
          throw ApiException('Token refresh failed - no access token in response');
        }
      } else {
        print('🔄 Token refresh failed with status ${response.statusCode}');
        throw ApiException('Token refresh failed', statusCode: response.statusCode);
      }
    } catch (e) {
      print('🔄 Token refresh exception: $e');

      // Try silent re-authentication as fallback
      if (_silentReAuthCallback != null) {
        print('🔄 Attempting silent re-authentication...');
        final success = await _silentReAuthCallback!();
        if (success) {
          print('🔄 Silent re-auth successful');
          return; // Token is now valid
        }
      }

      // Clear tokens if all fails
      await clearAuthToken();
      rethrow;
    } finally {
      _isRefreshingToken = false;
    }
  }

  /// Make a GET request
  Future<Map<String, dynamic>> get(
    String url, {
    Map<String, String>? headers,
    bool requiresAuth = true,
  }) async {
    try {
      final requestHeaders = _buildHeaders(headers, requiresAuth);
      
      final response = await _client
          .get(Uri.parse(url), headers: requestHeaders)
          .timeout(ApiConfig.requestTimeout);

      return await _handleResponseWithRetry(response, 'GET', url, requestHeaders, null);
    } on SocketException {
      throw ApiException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } on FormatException {
      throw ApiException('Invalid response format from server.');
    } catch (e) {
      if (e is ApiException) {
        rethrow; // Re-throw ApiException with original error message
      }
      throw ApiException('Unable to connect to server. Please try again.');
    }
  }

  /// Make a POST request
  Future<Map<String, dynamic>> post(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
    bool requiresAuth = true,
  }) async {
    try {
      final requestHeaders = _buildHeaders(headers, requiresAuth);
      final body = jsonEncode(data);

      final response = await _client
          .post(Uri.parse(url), headers: requestHeaders, body: body)
          .timeout(ApiConfig.requestTimeout);

      return await _handleResponseWithRetry(response, 'POST', url, requestHeaders, body);
    } on SocketException {
      throw ApiException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } on FormatException {
      throw ApiException('Invalid response format from server.');
    } catch (e) {
      if (e is ApiException) {
        rethrow; // Re-throw ApiException with original error message
      }
      throw ApiException('Unable to connect to server. Please try again.');
    }
  }

  /// Make a PUT request
  Future<Map<String, dynamic>> put(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
    bool requiresAuth = true,
  }) async {
    try {
      final requestHeaders = _buildHeaders(headers, requiresAuth);
      final body = jsonEncode(data);

      final response = await _client
          .put(Uri.parse(url), headers: requestHeaders, body: body)
          .timeout(ApiConfig.requestTimeout);

      return await _handleResponseWithRetry(response, 'PUT', url, requestHeaders, body);
    } on SocketException {
      throw ApiException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } on FormatException {
      throw ApiException('Invalid response format from server.');
    } catch (e) {
      if (e is ApiException) {
        rethrow; // Re-throw ApiException with original error message
      }
      throw ApiException('Unable to connect to server. Please try again.');
    }
  }

  /// Make a DELETE request
  Future<Map<String, dynamic>> delete(
    String url, {
    Map<String, String>? headers,
    bool requiresAuth = true,
  }) async {
    try {
      final requestHeaders = _buildHeaders(headers, requiresAuth);

      final response = await _client
          .delete(Uri.parse(url), headers: requestHeaders)
          .timeout(ApiConfig.requestTimeout);

      return await _handleResponseWithRetry(response, 'DELETE', url, requestHeaders, null);
    } on SocketException {
      throw ApiException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } on FormatException {
      throw ApiException('Invalid response format from server.');
    } catch (e) {
      if (e is ApiException) {
        rethrow; // Re-throw ApiException with original error message
      }
      throw ApiException('Unable to connect to server. Please try again.');
    }
  }

  /// Build request headers
  Map<String, String> _buildHeaders(
    Map<String, String>? customHeaders,
    bool requiresAuth,
  ) {
    Map<String, String> headers;

    if (requiresAuth && _authToken != null) {
      headers = ApiConfig.getAuthHeaders(_authToken);
    } else {
      // Even for public endpoints, we need the API key for the gateway
      headers = ApiConfig.getAuthHeaders(null);
    }

    if (customHeaders != null) {
      headers.addAll(customHeaders);
    }

    return headers;
  }

  /// Handle HTTP response with automatic token refresh for 401 errors
  Future<Map<String, dynamic>> _handleResponseWithRetry(
    http.Response response,
    String method,
    String url,
    Map<String, String> headers,
    String? body,
  ) async {
    final statusCode = response.statusCode;

    // If 401 and we have a token, try to refresh it (with retry limit)
    if (statusCode == 401 && _authToken != null && !_isRefreshingToken) {
      // Check if we've exceeded max retries
      if (_refreshRetryCount >= _maxRefreshRetries) {
        print('🔒 Token refresh max retries reached ($_refreshRetryCount/$_maxRefreshRetries)');
        await clearAuthToken();
        return _handleResponse(response); // Return original 401
      }

      _refreshRetryCount++;
      print('🔄 Got 401 response, attempting token refresh (attempt $_refreshRetryCount/$_maxRefreshRetries)...');

      try {
        await _refreshTokenIfNeeded();

        // Retry the request with the new token
        final newHeaders = Map<String, String>.from(headers);
        if (_authToken != null) {
          newHeaders['Authorization'] = 'Bearer $_authToken';
        }

        http.Response retryResponse;
        switch (method.toUpperCase()) {
          case 'GET':
            retryResponse = await _client.get(Uri.parse(url), headers: newHeaders).timeout(ApiConfig.requestTimeout);
            break;
          case 'POST':
            retryResponse = await _client.post(Uri.parse(url), headers: newHeaders, body: body).timeout(ApiConfig.requestTimeout);
            break;
          case 'PUT':
            retryResponse = await _client.put(Uri.parse(url), headers: newHeaders, body: body).timeout(ApiConfig.requestTimeout);
            break;
          case 'DELETE':
            retryResponse = await _client.delete(Uri.parse(url), headers: newHeaders).timeout(ApiConfig.requestTimeout);
            break;
          default:
            throw ApiException('Unsupported HTTP method: $method');
        }

        print('🔄 Retry response status: ${retryResponse.statusCode}');

        // If retry succeeds, reset counter
        if (retryResponse.statusCode >= 200 && retryResponse.statusCode < 300) {
          _refreshRetryCount = 0;
        }

        return _handleResponse(retryResponse);
      } catch (e) {
        print('🔄 Token refresh failed: $e');
        // If refresh fails, proceed with original 401 error handling
      }
    }

    return _handleResponse(response);
  }

  /// Handle HTTP response
  Map<String, dynamic> _handleResponse(http.Response response) {
    final statusCode = response.statusCode;
    
    try {
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      
      if (statusCode >= 200 && statusCode < 300) {
        return responseData;
      } else {
        // Enhanced error message extraction for ScanGas backend format
        String errorMessage = 'Request failed with status $statusCode';
        String? errorCode;
        
        // Handle ScanGas backend error format: {"error": {"code": "OTP_EXPIRED", "message": "OTP has expired"}}
        if (responseData['error'] is Map) {
          final errorObj = responseData['error'] as Map<String, dynamic>;
          errorCode = errorObj['code']?.toString();
          errorMessage = errorObj['message']?.toString() ?? 
                        errorObj['detail']?.toString() ?? 
                        errorMessage;
        } 
        // Fallback to direct fields
        else if (responseData['error'] is String) {
          errorMessage = responseData['error'];
        } else if (responseData['message'] is String) {
          errorMessage = responseData['message'];
        } else if (responseData['detail'] is String) {
          errorMessage = responseData['detail'];
        }
        
        print('🔍 API Error: Status $statusCode, Message: $errorMessage');
        print('🔍 About to throw ApiException with statusCode: $statusCode');
        throw ApiException(errorMessage, 
                         statusCode: statusCode, 
                         details: responseData);
      }
    } on FormatException {
      if (statusCode >= 200 && statusCode < 300) {
        return {'success': true, 'data': response.body};
      } else {
        print('🔍 API Error: Status $statusCode, Body: ${response.body}');
        throw ApiException('Request failed with status $statusCode', 
                         statusCode: statusCode);
      }
    }
  }

  /// Close the HTTP client
  void dispose() {
    _client.close();
  }
}

/// Custom exception class for API errors
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? details;

  const ApiException(
    this.message, {
    this.statusCode,
    this.details,
  });

  @override
  String toString() => message;

  bool get isNetworkError => statusCode == null;
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isServerError => statusCode != null && statusCode! >= 500;
}