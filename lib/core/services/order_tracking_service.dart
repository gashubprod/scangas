import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/api_config.dart';
import '../utils/logger.dart';
import 'auth_service.dart';
import 'api_service.dart';

/// Real-time order tracking service for customers
/// Listens for driver acceptance, pickup, delivery status updates
class OrderTrackingService {
  static final OrderTrackingService _instance = OrderTrackingService._internal();
  factory OrderTrackingService() => _instance;
  static OrderTrackingService get instance => _instance;
  OrderTrackingService._internal();

  final AuthService _authService = AuthService.instance;
  final ApiService _apiService = ApiService();

  // WebSocket connection for dispatch service (order status)
  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSubscription;

  // WebSocket connection for tracking service (driver location)
  WebSocketChannel? _trackingWsChannel;
  StreamSubscription? _trackingWsSubscription;

  // Stream controllers for different order events
  final StreamController<OrderStatusUpdate> _orderStatusController =
      StreamController<OrderStatusUpdate>.broadcast();
  final StreamController<DriverUpdate> _driverUpdateController =
      StreamController<DriverUpdate>.broadcast();
  final StreamController<DriverLocationUpdate> _locationUpdateController =
      StreamController<DriverLocationUpdate>.broadcast();
  final StreamController<String> _connectionController =
      StreamController<String>.broadcast();

  // Connection state
  bool _isConnected = false;
  bool _isTrackingConnected = false;
  bool _isPollingActive = false;
  String? _currentOrderId;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  Timer? _locationPollTimer;

  // Streams
  Stream<OrderStatusUpdate> get orderStatusUpdates => _orderStatusController.stream;
  Stream<DriverUpdate> get driverUpdates => _driverUpdateController.stream;
  Stream<DriverLocationUpdate> get locationUpdates => _locationUpdateController.stream;
  Stream<String> get connectionStatus => _connectionController.stream;

  bool get isConnected => _isConnected;
  bool get isTrackingConnected => _isTrackingConnected;
  String? get currentOrderId => _currentOrderId;

  /// Start tracking a specific order
  Future<void> startTracking(String orderId) async {
    _currentOrderId = orderId;

    // CRITICAL: Start location polling FIRST - this is the reliable fallback
    // WebSocket connections may fail but polling should always work
    _startLocationPolling();
    print('🔄 Started tracking order: $orderId');

    // Try to connect WebSockets (non-blocking, failures are handled internally)
    try {
      await _connectWebSocket();
    } catch (e) {
      print('⚠️ Dispatch WebSocket connection failed: $e (polling continues)');
    }

    try {
      await _connectTrackingWebSocket();
    } catch (e) {
      print('⚠️ Tracking WebSocket connection failed: $e (polling continues)');
    }
  }

  /// Stop tracking current order
  /// If newOrderId is provided, only stop if it matches (prevents race conditions during navigation)
  Future<void> stopTracking({String? onlyIfOrderId}) async {
    // If onlyIfOrderId is specified, only stop if we're tracking that specific order
    // This prevents the old screen from stopping tracking that the new screen started
    if (onlyIfOrderId != null && _currentOrderId != onlyIfOrderId) {
      print('🛑 Skip stopTracking - different order now tracked: $_currentOrderId vs $onlyIfOrderId');
      return;
    }

    _currentOrderId = null;
    _isPollingActive = false; // Stop the polling loop
    _locationPollTimer?.cancel();
    await _disconnectWebSocket();
    await _disconnectTrackingWebSocket();
    print('🛑 Stopped order tracking');
  }

  /// Connect to WebSocket for real-time updates
  Future<void> _connectWebSocket() async {
    try {
      if (_wsChannel != null) {
        await _disconnectWebSocket();
      }

      if (_currentOrderId == null) {
        print('❌ Cannot connect: No order ID specified');
        return;
      }

      // Create WebSocket URL for order tracking - DIRECT DISPATCH SERVICE CALL
      // Endpoint: /ws/customer/order/{orderID} per dispatch-service router.go:80
      final wsUrl = '${ApiConfig.dispatchServiceUrl.replaceFirst('https:', 'wss:')}/ws/customer/order/$_currentOrderId';

      // Use proper headers for direct service call (no API key needed)
      final headers = ApiConfig.getWebSocketHeaders(_authService.authToken, isGatewayCall: false);

      print('🔗 Connecting to WebSocket: $wsUrl');
      _wsChannel = IOWebSocketChannel.connect(wsUrl, headers: headers);
      
      _wsSubscription = _wsChannel!.stream.listen(
        _handleWebSocketMessage,
        onDone: _handleWebSocketDisconnection,
        onError: _handleWebSocketError,
        cancelOnError: false,
      );

      _isConnected = true;
      _connectionController.add('connected');
      print('✅ WebSocket connected successfully');
      
      // Start heartbeat to maintain connection
      _startHeartbeat();
      
      // Send initial tracking request
      _sendTrackingRequest();
      
    } catch (e) {
      print('❌ Failed to connect WebSocket: $e');
      _scheduleReconnection();
    }
  }

  /// Send tracking request to backend
  void _sendTrackingRequest() {
    if (_wsChannel != null && _currentOrderId != null) {
      final message = {
        'type': 'track_order',
        'order_id': _currentOrderId,
        'timestamp': DateTime.now().toIso8601String(),
      };
      
      try {
        _wsChannel!.sink.add(jsonEncode(message));
        print('📡 Sent tracking request for order: $_currentOrderId');
      } catch (e) {
        print('❌ Failed to send tracking request: $e');
      }
    }
  }

  /// Handle WebSocket messages
  void _handleWebSocketMessage(dynamic data) {
    try {
      final message = jsonDecode(data.toString()) as Map<String, dynamic>;
      final type = message['type'] as String?;
      final payload = message['payload'] as Map<String, dynamic>?;

      if (payload == null) return;

      print('📨 Received WebSocket message: $type');

      switch (type) {
        case 'order_status_update':
          _handleOrderStatusUpdate(payload);
          break;
        case 'driver_assigned':
          _handleDriverAssigned(payload);
          break;
        case 'driver_accepted':
          _handleDriverAccepted(payload);
          break;
        case 'order_offer_accepted':
          // NEW: Handle when driver accepts order offer (from dispatch service)
          _handleOrderOfferAccepted(payload);
          break;
        case 'driver_location_update':
          _handleDriverLocationUpdate(payload);
          break;
        case 'pickup_completed':
          _handlePickupCompleted(payload);
          break;
        case 'delivery_started':
          _handleDeliveryStarted(payload);
          break;
        case 'delivery_completed':
          _handleDeliveryCompleted(payload);
          break;
        case 'order_cancelled':
          _handleOrderCancelled(payload);
          break;
        case 'pong':
          // Heartbeat response - connection is alive
          break;
        default:
          print('⚠️ Unknown WebSocket message type: $type');
      }
    } catch (e) {
      print('❌ Failed to handle WebSocket message: $e');
    }
  }

  /// Handle order status updates
  void _handleOrderStatusUpdate(Map<String, dynamic> data) {
    try {
      final update = OrderStatusUpdate.fromJson(data);
      _orderStatusController.add(update);
      print('📊 Order status update: ${update.status} - ${update.message}');
    } catch (e) {
      print('❌ Failed to handle order status update: $e');
    }
  }

  /// Handle driver assignment
  void _handleDriverAssigned(Map<String, dynamic> data) {
    try {
      final driverUpdate = DriverUpdate.fromJson(data);
      _driverUpdateController.add(driverUpdate);
      
      // Also send as order status update
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'driver_assigned',
        message: 'Driver ${driverUpdate.driverName} has been assigned to your order',
        timestamp: DateTime.now(),
        driverInfo: driverUpdate,
      ));
      
      print('🚗 Driver assigned: ${driverUpdate.driverName}');
    } catch (e) {
      print('❌ Failed to handle driver assignment: $e');
    }
  }

  /// Handle driver acceptance - THIS IS THE KEY EVENT
  void _handleDriverAccepted(Map<String, dynamic> data) {
    try {
      final driverUpdate = DriverUpdate.fromJson(data);
      _driverUpdateController.add(driverUpdate);

      // Send critical order status update for driver acceptance
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'driver_accepted',
        message: 'Driver ${driverUpdate.driverName} has accepted your order!',
        timestamp: DateTime.now(),
        driverInfo: driverUpdate,
        metadata: {
          'auto_transition': true, // Flag for automatic screen transition
          'transition_to': 'tracking_screen',
          'driver_eta': driverUpdate.estimatedArrival,
          'driver_phone': driverUpdate.driverPhone,
        },
      ));

      print('✅ DRIVER ACCEPTED ORDER: ${driverUpdate.driverName}');
      print('🔄 TRIGGERING AUTO-TRANSITION TO TRACKING SCREEN');
    } catch (e) {
      print('❌ Failed to handle driver acceptance: $e');
    }
  }

  /// Handle order offer acceptance - ENTERPRISE UBER-LIKE SYSTEM
  void _handleOrderOfferAccepted(Map<String, dynamic> data) {
    try {
      // Extract offer acceptance data
      final offerId = data['offer_id']?.toString() ?? '';
      final orderId = data['order_id']?.toString() ?? _currentOrderId;
      final driverId = data['driver_id']?.toString() ?? '';
      final acceptedAt = data['accepted_at']?.toString() ?? DateTime.now().toIso8601String();
      final driverLocation = data['driver_location'] as Map<String, dynamic>?;

      // Create driver update from acceptance data
      final driverUpdate = DriverUpdate(
        driverId: driverId,
        driverName: 'Driver', // Will be resolved later
        driverPhone: null,
        latitude: driverLocation?['latitude']?.toDouble(),
        longitude: driverLocation?['longitude']?.toDouble(),
        estimatedArrival: 15.0, // Default 15 minutes
      );

      _driverUpdateController.add(driverUpdate);

      // Send CRITICAL order status update for offer acceptance
      _orderStatusController.add(OrderStatusUpdate(
        orderId: orderId!,
        status: 'offer_accepted',
        message: 'A driver has accepted your order and is on the way!',
        timestamp: DateTime.now(),
        driverInfo: driverUpdate,
        metadata: {
          'auto_transition': true, // CRITICAL: Flag for automatic screen transition
          'transition_to': 'tracking_screen',
          'offer_id': offerId,
          'driver_id': driverId,
          'accepted_at': acceptedAt,
          'dispatch_created': true,
          'tracking_enabled': true,
        },
      ));

      print('🎯 ORDER OFFER ACCEPTED - UBER-LIKE TRANSITION!');
      print('📱 Auto-transitioning customer to tracking screen...');
      print('🚗 Driver ID: $driverId');
      print('📍 Driver Location: ${driverLocation?['latitude']}, ${driverLocation?['longitude']}');
    } catch (e) {
      print('❌ Failed to handle order offer acceptance: $e');
    }
  }

  /// Handle driver location updates
  void _handleDriverLocationUpdate(Map<String, dynamic> data) {
    try {
      final driverUpdate = DriverUpdate.fromJson(data);
      _driverUpdateController.add(driverUpdate);
      print('📍 Driver location update: ${driverUpdate.driverName}');
    } catch (e) {
      print('❌ Failed to handle driver location update: $e');
    }
  }

  /// Handle pickup completion
  void _handlePickupCompleted(Map<String, dynamic> data) {
    try {
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'picked_up',
        message: 'Order picked up, driver is on the way to you!',
        timestamp: DateTime.now(),
      ));
      print('📦 Pickup completed');
    } catch (e) {
      print('❌ Failed to handle pickup completion: $e');
    }
  }

  /// Handle delivery start
  void _handleDeliveryStarted(Map<String, dynamic> data) {
    try {
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'enroute',
        message: 'Driver is on the way to your location!',
        timestamp: DateTime.now(),
      ));
      print('🚚 Delivery started - driver en route');
    } catch (e) {
      print('❌ Failed to handle delivery start: $e');
    }
  }

  /// Handle delivery completion
  void _handleDeliveryCompleted(Map<String, dynamic> data) {
    try {
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'delivered',
        message: 'Order delivered successfully!',
        timestamp: DateTime.now(),
      ));
      print('🎉 Delivery completed!');
    } catch (e) {
      print('❌ Failed to handle delivery completion: $e');
    }
  }

  /// Handle order cancellation
  void _handleOrderCancelled(Map<String, dynamic> data) {
    try {
      final reason = data['reason'] as String? ?? 'Order was cancelled';
      _orderStatusController.add(OrderStatusUpdate(
        orderId: _currentOrderId!,
        status: 'cancelled',
        message: reason,
        timestamp: DateTime.now(),
      ));
      print('❌ Order cancelled: $reason');
    } catch (e) {
      print('❌ Failed to handle order cancellation: $e');
    }
  }

  /// Start heartbeat to maintain connection
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_wsChannel != null && _isConnected) {
        try {
          _wsChannel!.sink.add(jsonEncode({'type': 'ping'}));
        } catch (e) {
          print('⚠️ Failed to send heartbeat: $e');
          timer.cancel();
          _handleWebSocketDisconnection();
        }
      } else {
        timer.cancel();
      }
    });
  }

  /// Handle WebSocket disconnection
  void _handleWebSocketDisconnection() {
    _isConnected = false;
    _connectionController.add('disconnected');
    print('⚠️ WebSocket disconnected');
    _scheduleReconnection();
  }

  /// Handle WebSocket errors
  void _handleWebSocketError(error) {
    print('❌ WebSocket error: $error');
    _isConnected = false;
    _connectionController.add('error');
    _scheduleReconnection();
  }

  /// Schedule WebSocket reconnection
  void _scheduleReconnection() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (_currentOrderId != null && !_isConnected) {
        print('🔄 Attempting WebSocket reconnection...');
        _connectWebSocket();
      }
    });
  }

  /// Disconnect WebSocket
  Future<void> _disconnectWebSocket() async {
    _heartbeatTimer?.cancel();
    _wsSubscription?.cancel();
    await _wsChannel?.sink.close();
    _wsChannel = null;
    _isConnected = false;
    _reconnectTimer?.cancel();
  }

  // ============== TRACKING SERVICE INTEGRATION ==============

  /// Connect to tracking service WebSocket for real-time driver location
  Future<void> _connectTrackingWebSocket() async {
    try {
      if (_trackingWsChannel != null) {
        await _disconnectTrackingWebSocket();
      }

      if (_currentOrderId == null) {
        print('❌ Cannot connect tracking: No order ID specified');
        return;
      }

      // Create WebSocket URL for tracking service
      final wsUrl = '${ApiConfig.trackingServiceUrl.replaceFirst('https:', 'wss:')}/ws/track?order_id=$_currentOrderId';
      final headers = ApiConfig.getWebSocketHeaders(_authService.authToken);

      print('📍 Connecting to Tracking WebSocket: $wsUrl');
      _trackingWsChannel = IOWebSocketChannel.connect(wsUrl, headers: headers);

      _trackingWsSubscription = _trackingWsChannel!.stream.listen(
        _handleTrackingMessage,
        onDone: () {
          print('📍 Tracking WebSocket disconnected');
          _isTrackingConnected = false;
        },
        onError: (error) {
          print('📍 Tracking WebSocket error: $error');
          _isTrackingConnected = false;
        },
        cancelOnError: false,
      );

      _isTrackingConnected = true;
      print('✅ Tracking WebSocket connected');
    } catch (e) {
      print('❌ Failed to connect tracking WebSocket: $e');
    }
  }

  /// Handle tracking service messages
  void _handleTrackingMessage(dynamic data) {
    try {
      final message = jsonDecode(data.toString()) as Map<String, dynamic>;
      final type = message['type'] as String?;

      print('📍 Tracking message: $type');

      if (type == 'location') {
        final location = DriverLocationUpdate.fromJson(message);
        _locationUpdateController.add(location);
        print('📍 Driver location: ${location.lat}, ${location.lng} @ ${location.speedKph} km/h');
      }
    } catch (e) {
      print('❌ Failed to handle tracking message: $e');
    }
  }

  /// Disconnect tracking WebSocket
  Future<void> _disconnectTrackingWebSocket() async {
    _trackingWsSubscription?.cancel();
    await _trackingWsChannel?.sink.close();
    _trackingWsChannel = null;
    _isTrackingConnected = false;
  }

  /// Start polling for driver location (fallback when WebSocket fails)
  void _startLocationPolling() {
    print('📍 Starting location polling for order: $_currentOrderId');
    _locationPollTimer?.cancel();
    _isPollingActive = true;

    // Start the polling loop immediately using Timer to ensure it runs in the event loop
    print('📍 Scheduling poll loop, _isPollingActive=$_isPollingActive');
    Timer.run(() {
      print('📍 Timer.run executing, calling _pollLocationLoop');
      _pollLocationLoop();
    });
  }

  /// Recursive polling loop using Future.delayed (more reliable than Timer.periodic with async)
  Future<void> _pollLocationLoop() async {
    if (!_isPollingActive || _currentOrderId == null) {
      print('📍 Location polling stopped');
      return;
    }

    try {
      print('📍 Polling location for order: $_currentOrderId');
      final location = await getLastDriverLocation(_currentOrderId!);
      if (location != null) {
        print('📍 Got location: ${location.lat}, ${location.lng}');
        _locationUpdateController.add(location);
      } else {
        print('📍 No location data yet');
      }
    } catch (e) {
      print('📍 Location poll error: $e');
    }

    // Schedule next poll after 5 seconds if still active
    if (_isPollingActive && _currentOrderId != null) {
      await Future.delayed(const Duration(seconds: 5));
      _pollLocationLoop(); // Recursive call
    }
  }

  /// Get last known driver location via HTTP
  Future<DriverLocationUpdate?> getLastDriverLocation(String orderId) async {
    try {
      final url = ApiConfig.getTrackingUrl('/v1/tracking/orders/$orderId/last');
      final token = _authService.authToken;

      // Verbose debug logging
      print('📍 ======== TRACKING API CALL ========');
      print('📍 Order ID: $orderId');
      print('📍 URL: $url');
      print('📍 Auth token: ${token != null ? "${token.substring(0, 50)}..." : "NULL (NO TOKEN!)"}');

      if (token == null || token.isEmpty) {
        print('📍 ⚠️ WARNING: No auth token available for tracking request!');
        return null;
      }

      final headers = ApiConfig.getAuthHeaders(token);
      print('📍 Headers: $headers');

      print('📍 Making HTTP GET request...');
      final response = await http.get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      print('📍 Response status: ${response.statusCode}');
      print('📍 Response body: ${response.body}');
      print('📍 =====================================');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        print('📍 ✅ SUCCESS: Got location data!');
        return DriverLocationUpdate.fromJson(data);
      } else if (response.statusCode == 404) {
        // No location yet - driver hasn't started tracking
        print('📍 ℹ️ No location data yet (404)');
        return null;
      } else {
        print('📍 ❌ Get location failed: ${response.statusCode}');
        return null;
      }
    } catch (e, stackTrace) {
      print('📍 ❌ Get location error: $e');
      print('📍 Stack trace: $stackTrace');
      return null;
    }
  }

  /// Get driver tracking path/history
  Future<List<DriverLocationUpdate>> getDriverPath(String orderId, {DateTime? since}) async {
    try {
      var url = ApiConfig.getTrackingUrl('/v1/tracking/orders/$orderId/path');
      if (since != null) {
        url += '?since=${since.toIso8601String()}';
      }

      final headers = ApiConfig.getAuthHeaders(_authService.authToken);
      final response = await http.get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final path = data['path'] as List<dynamic>? ?? [];
        return path.map((p) => DriverLocationUpdate.fromJson(p)).toList();
      }
      return [];
    } catch (e) {
      print('📍 Get path error: $e');
      return [];
    }
  }

  /// Dispose resources
  void dispose() {
    _locationPollTimer?.cancel();
    _disconnectWebSocket();
    _disconnectTrackingWebSocket();
    _orderStatusController.close();
    _driverUpdateController.close();
    _locationUpdateController.close();
    _connectionController.close();
  }
}

/// Order status update model
class OrderStatusUpdate {
  final String orderId;
  final String status;
  final String message;
  final DateTime timestamp;
  final DriverUpdate? driverInfo;
  final Map<String, dynamic>? metadata;

  const OrderStatusUpdate({
    required this.orderId,
    required this.status,
    required this.message,
    required this.timestamp,
    this.driverInfo,
    this.metadata,
  });

  factory OrderStatusUpdate.fromJson(Map<String, dynamic> json) {
    return OrderStatusUpdate(
      orderId: json['order_id']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      timestamp: json['timestamp'] != null 
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      driverInfo: json['driver_info'] != null 
          ? DriverUpdate.fromJson(json['driver_info'])
          : null,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }
}

/// Driver update model
class DriverUpdate {
  final String driverId;
  final String driverName;
  final String? driverPhone;
  final String? driverPhoto;
  final double? latitude;
  final double? longitude;
  final double? estimatedArrival; // minutes
  final String? vehicleInfo;
  final double? driverRating;

  const DriverUpdate({
    required this.driverId,
    required this.driverName,
    this.driverPhone,
    this.driverPhoto,
    this.latitude,
    this.longitude,
    this.estimatedArrival,
    this.vehicleInfo,
    this.driverRating,
  });

  factory DriverUpdate.fromJson(Map<String, dynamic> json) {
    return DriverUpdate(
      driverId: json['driver_id']?.toString() ?? '',
      driverName: json['driver_name']?.toString() ?? 'Driver',
      driverPhone: json['driver_phone']?.toString(),
      driverPhoto: json['driver_photo']?.toString(),
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
      estimatedArrival: json['estimated_arrival']?.toDouble(),
      vehicleInfo: json['vehicle_info']?.toString(),
      driverRating: json['driver_rating']?.toDouble(),
    );
  }
}

/// Driver location update from tracking service
class DriverLocationUpdate {
  final String orderId;
  final DateTime timestamp;
  final double lat;
  final double lng;
  final double? speedKph;
  final double? headingDeg;
  final double? accuracyM;

  const DriverLocationUpdate({
    required this.orderId,
    required this.timestamp,
    required this.lat,
    required this.lng,
    this.speedKph,
    this.headingDeg,
    this.accuracyM,
  });

  factory DriverLocationUpdate.fromJson(Map<String, dynamic> json) {
    return DriverLocationUpdate(
      orderId: json['order_id']?.toString() ?? '',
      timestamp: json['ts'] != null
          ? DateTime.tryParse(json['ts'].toString()) ?? DateTime.now()
          : DateTime.now(),
      lat: (json['lat'] ?? 0.0).toDouble(),
      lng: (json['lng'] ?? 0.0).toDouble(),
      speedKph: json['speed_kph']?.toDouble(),
      headingDeg: json['heading_deg']?.toDouble(),
      accuracyM: json['accuracy_m']?.toDouble(),
    );
  }

  /// Calculate ETA in minutes based on distance and speed
  double calculateEtaMinutes(double distanceKm) {
    if (speedKph == null || speedKph! <= 0) {
      // Default 30 km/h if no speed data
      return (distanceKm / 30) * 60;
    }
    return (distanceKm / speedKph!) * 60;
  }
}