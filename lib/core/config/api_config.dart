/// API configuration for the ScanGas backend services
class ApiConfig {
  // Environment
  static const bool isDevelopment = true; // Change to false for production

  // AZURE CONTAINER APPS SERVICE URLs (PRODUCTION - UPDATED 2025-10-29)
  // ✅ MIGRATED TO AZURE - All services now running on Azure Container Apps
  static const String authServiceUrl = 'https://ca-auth-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';
  static const String orderServiceUrl = 'https://ca-order-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';
  static const String dispatchServiceUrl = 'https://ca-dispatch-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';
  static const String profileServiceUrl = 'https://ca-profile-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';
  static const String paymentServiceUrl = 'https://ca-payment-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';
  static const String trackingServiceUrl = 'https://ca-tracking-service.proudcoast-bab0add2.centralus.azurecontainerapps.io';

  // ⚠️ SERVICES NOT YET DEPLOYED TO AZURE
  static const String notificationServiceUrl = 'https://notification-service-130637212066.us-central1.run.app';  // Legacy GCP
  static const String analyticsServiceUrl = 'https://analytics-service-130637212066.us-central1.run.app';   // Legacy GCP
  static const String receiptServiceUrl = 'https://receipt-service-cxbz6mf4xq-uc.a.run.app';   // Legacy GCP

  // Legacy API Gateway URL (for fallback if needed)
  static const String apiGatewayUrl = 'https://scangas-api-gateway-1o0i0tya.uc.gateway.dev';

  // Service path prefixes (no longer needed for direct calls)
  static const String authServicePath = '/auth';
  static const String profileServicePath = '/profile';
  static const String orderServicePath = '/order';
  static const String dispatchServicePath = '/dispatch';
  static const String trackingServicePath = '/tracking';
  static const String notificationServicePath = '/notification';
  static const String paymentServicePath = '/payment';
  static const String receiptServicePath = '/receipt';
  static const String analyticsServicePath = '/analytics';
  
  // Auth endpoints (direct service calls)
  static const String registerEndpoint = '/signup';
  static const String verifyOtpEndpoint = '/verify-otp';
  static const String loginEndpoint = '/login';
  static const String refreshTokenEndpoint = '/refresh';
  
  // Profile endpoints (direct service calls)
  static const String profileEndpoint = '/v1/profile';
  static const String updateProfileEndpoint = '/v1/profiles';
  static const String addressesEndpoint = '/v1/profiles/addresses';

  // Order endpoints (direct service calls)
  static const String ordersEndpoint = '/v1/orders';
  static const String createOrderEndpoint = '/v1/orders/simple';
  static const String orderHistoryEndpoint = '/v1/orders';

  // Product catalog endpoints (direct service calls via Profile Service)
  static const String catalogBrandsEndpoint = '/catalog/brands';
  static const String catalogSizesEndpoint = '/catalog/sizes';
  static const String catalogProductsEndpoint = '/catalog/products';
  
  // Tracking endpoints (direct service calls)
  static const String trackOrderEndpoint = '/v1/track';
  static const String orderStatusEndpoint = '/v1/orders';

  // Dispatch tracking endpoints (direct service calls)
  static const String dispatchByOrderEndpoint = '/v1/dispatches/by-order';
  static const String dispatchActiveEndpoint = '/v1/dispatches/active';

  // Notification endpoints (direct service calls)
  static const String notificationsEndpoint = '/v1/notifications';

  // Payment endpoints (direct service calls)
  static const String paymentEndpoint = '/v1/payments';
  static const String paymentMethodsEndpoint = '/v1/methods';

  // Receipt endpoints (direct service calls)
  static const String receiptsEndpoint = '/v1/receipts';

  // Dispatch endpoints (direct service calls)
  static const String dispatchDriverActiveEndpoint = '/v1/dispatches/driver/active';
  static const String orderOffersEndpoint = '/v1/offers';
  static const String acceptOfferEndpoint = '/v1/offers';  // + /{id}/accept
  static const String rejectOfferEndpoint = '/v1/offers';  // + /{id}/reject
  
  // Request timeout
  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration connectTimeout = Duration(seconds: 15);
  
  // Headers
  static Map<String, String> get defaultHeaders => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'User-Agent': 'ScanGas-Flutter-App/1.0.0',
  };
  
  // Get full URL for direct service calls (no longer using gateway)
  static String getUrl(String endpoint) {
    // This method is deprecated - use specific service methods instead
    return '$apiGatewayUrl$endpoint';
  }

  // Convenience methods for different services (HYBRID: DIRECT + FALLBACK)

  // ✅ DIRECT SERVICE CALLS (verified working)
  static String getAuthUrl(String endpoint) {
    return '$authServiceUrl$endpoint';
  }

  static String getOrderUrl(String endpoint) {
    return '$orderServiceUrl$endpoint';
  }

  static String getDispatchUrl(String endpoint) {
    return '$dispatchServiceUrl$endpoint';
  }

  // ✅ MORE DIRECT SERVICE CALLS (now verified working)
  static String getProfileUrl(String endpoint) {
    return '$profileServiceUrl$endpoint';
  }

  static String getNotificationUrl(String endpoint) {
    return '$notificationServiceUrl$endpoint';
  }

  static String getAnalyticsUrl(String endpoint) {
    return '$analyticsServiceUrl$endpoint';
  }

  // ✅ NOW AVAILABLE ON AZURE
  static String getTrackingUrl(String endpoint) {
    // Tracking service now on Azure
    return '$trackingServiceUrl$endpoint';
  }

  static String getPaymentUrl(String endpoint) {
    // Payment service now on Azure
    return '$paymentServiceUrl$endpoint';
  }

  static String getReceiptUrl(String endpoint) {
    // Receipt service not yet migrated - use legacy GCP
    return '$receiptServiceUrl$endpoint';
  }
  
  // API Key for Gateway access (legacy - no longer needed for direct service calls)
  static const String apiKey = 'scangas-mobile-app-key-2025';

  // Get headers with auth token (HYBRID: supports both direct and gateway calls)
  static Map<String, String> getAuthHeaders(String? token, {bool isGatewayCall = false}) {
    final headers = Map<String, String>.from(defaultHeaders);

    // Include API key only for gateway calls
    if (isGatewayCall) {
      headers['x-api-key'] = apiKey;
    }

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // Get headers for WebSocket connections (HYBRID)
  static Map<String, String> getWebSocketHeaders(String? token, {bool isGatewayCall = false}) {
    final headers = <String, String>{};

    // Include API key only for gateway calls
    if (isGatewayCall) {
      headers['x-api-key'] = apiKey;
    }

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // Legacy method for API Gateway (backward compatibility)
  static Map<String, String> getGatewayHeaders(String? token) {
    return getAuthHeaders(token, isGatewayCall: true);
  }

  // Check if URL is using API Gateway
  static bool isUsingGateway(String url) {
    return url.contains(apiGatewayUrl);
  }
}