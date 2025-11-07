import 'dart:convert';
import 'dart:async';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/api_config.dart';
import '../utils/logger.dart';
import 'auth_service.dart';

/// Real-time order tracking service for customers
/// Listens for driver acceptance, pickup, delivery status updates
class OrderTrackingService {
  static final OrderTrackingService _instance = OrderTrackingService._internal();
  factory OrderTrackingService() => _instance;
  static OrderTrackingService get instance => _instance;
  OrderTrackingService._internal();

  final AuthService _authService = AuthService.instance;
  
  // WebSocket connection
  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSubscription;
  
  // Stream controllers for different order events
  final StreamController<OrderStatusUpdate> _orderStatusController = 
      StreamController<OrderStatusUpdate>.broadcast();
  final StreamController<DriverUpdate> _driverUpdateController = 
      StreamController<DriverUpdate>.broadcast();
  final StreamController<String> _connectionController = 
      StreamController<String>.broadcast();

  // Connection state
  bool _isConnected = false;
  String? _currentOrderId;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;

  // Streams
  Stream<OrderStatusUpdate> get orderStatusUpdates => _orderStatusController.stream;
  Stream<DriverUpdate> get driverUpdates => _driverUpdateController.stream;
  Stream<String> get connectionStatus => _connectionController.stream;
  
  bool get isConnected => _isConnected;
  String? get currentOrderId => _currentOrderId;

  /// Start tracking a specific order
  Future<void> startTracking(String orderId) async {
    try {
      _currentOrderId = orderId;
      await _connectWebSocket();
      print('🔄 Started tracking order: $orderId');
    } catch (e) {
      print('❌ Failed to start tracking order: $e');
    }
  }

  /// Stop tracking current order
  Future<void> stopTracking() async {
    _currentOrderId = null;
    await _disconnectWebSocket();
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

  /// Dispose resources
  void dispose() {
    _disconnectWebSocket();
    _orderStatusController.close();
    _driverUpdateController.close();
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