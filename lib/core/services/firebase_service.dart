import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_service.dart';
import '../config/api_config.dart';

/// Firebase Cloud Messaging service for push notifications
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  String? _fcmToken;

  /// Initialize Firebase and request notification permissions
  Future<void> initialize() async {
    try {
      print('🔥 Initializing Firebase...');

      // Request permission for notifications
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      print('📱 Notification permission: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        // Get FCM token
        _fcmToken = await _messaging.getToken();
        print('🔑 FCM Token: $_fcmToken');

        // Send token to backend
        if (_fcmToken != null) {
          await _sendTokenToBackend(_fcmToken!);
        }

        // Handle token refresh
        _messaging.onTokenRefresh.listen((newToken) {
          print('🔄 FCM Token refreshed: $newToken');
          _fcmToken = newToken;
          _sendTokenToBackend(newToken);
        });

        // Set up message handlers
        _setupMessageHandlers();
      } else {
        print('⚠️ Notification permission denied');
      }
    } catch (e) {
      print('❌ Firebase initialization error: $e');
    }
  }

  /// Send FCM token to backend notification service
  Future<void> _sendTokenToBackend(String token) async {
    try {
      final apiService = ApiService();
      final url = 'https://notification-service.jollypebble-ca99e9c1.westus2.azurecontainerapps.io/v1/devices/register';

      print('📤 Sending FCM token to backend...');

      final response = await apiService.post(
        url,
        {
          'fcm_token': token,
          'platform': 'android',
          'app_version': '1.0.0',
        },
        requiresAuth: true,
      );

      print('✅ FCM token registered: $response');
    } catch (e) {
      print('❌ Failed to register FCM token: $e');
    }
  }

  /// Set up handlers for different message states
  void _setupMessageHandlers() {
    // Handle messages when app is in foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📨 Foreground message received');
      print('Title: ${message.notification?.title}');
      print('Body: ${message.notification?.body}');
      print('Data: ${message.data}');

      _handleMessage(message);
    });

    // Handle messages when app is in background but opened from notification
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('📬 Notification opened app from background');
      print('Data: ${message.data}');

      _handleNotificationTap(message);
    });

    // Check if app was opened from a terminated state via notification
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('🚀 App opened from terminated state via notification');
        print('Data: ${message.data}');

        _handleNotificationTap(message);
      }
    });
  }

  /// Handle incoming message (foreground)
  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] ?? '';

    print('📋 Message type: $type');

    // You can show in-app notifications here
    // Or trigger UI updates based on message type
    switch (type) {
      case 'driver_assigned':
        print('🚗 Driver assigned to order ${data['order_id']}');
        // Trigger order refresh or show notification
        break;
      case 'driver_arrived':
        print('📍 Driver arrived at delivery location');
        // Show "Driver has arrived" notification
        break;
      case 'payment_confirmed':
        print('💰 Payment confirmed for order ${data['order_id']}');
        break;
      case 'order_completed':
        print('✅ Order ${data['order_id']} completed');
        break;
      default:
        print('ℹ️ Unknown notification type: $type');
    }
  }

  /// Handle notification tap (background/terminated)
  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] ?? '';

    print('👆 User tapped notification: $type');

    // Navigate to appropriate screen based on notification type
    switch (type) {
      case 'driver_assigned':
      case 'driver_arrived':
        final orderId = data['order_id'];
        print('Navigate to tracking screen for order: $orderId');
        // Navigator.pushNamed(context, '/tracking', arguments: orderId);
        break;
      case 'payment_confirmed':
      case 'order_completed':
        final orderId = data['order_id'];
        print('Navigate to order details: $orderId');
        // Navigator.pushNamed(context, '/order-details', arguments: orderId);
        break;
    }
  }

  /// Get current FCM token
  String? get fcmToken => _fcmToken;

  /// Unregister device token (call on logout)
  Future<void> unregister() async {
    if (_fcmToken != null) {
      try {
        final apiService = ApiService();
        final url = 'https://notification-service.jollypebble-ca99e9c1.westus2.azurecontainerapps.io/v1/devices/unregister';

        await apiService.post(
          url,
          {'fcm_token': _fcmToken},
          requiresAuth: true,
        );

        print('✅ FCM token unregistered');
      } catch (e) {
        print('❌ Failed to unregister FCM token: $e');
      }
    }
  }
}

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Initialize Firebase if not already initialized
  await Firebase.initializeApp();

  print('🌙 Background message received');
  print('Title: ${message.notification?.title}');
  print('Body: ${message.notification?.body}');
  print('Data: ${message.data}');
}
