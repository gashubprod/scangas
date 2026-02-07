import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_service.dart';
import '../config/api_config.dart';

/// Firebase Cloud Messaging service for push notifications
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  String? _fcmToken;

  /// Android notification channel for order updates
  static const AndroidNotificationChannel _orderChannel =
      AndroidNotificationChannel(
    'order_updates',
    'Order Updates',
    description: 'Notifications for order status updates',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  /// Initialize Firebase and request notification permissions
  Future<void> initialize() async {
    try {
      print('Initializing Firebase...');

      // Initialize local notifications
      await _initializeLocalNotifications();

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

      print('Notification permission: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        // Get FCM token
        _fcmToken = await _messaging.getToken();
        print('FCM Token: $_fcmToken');

        // Send token to backend
        if (_fcmToken != null) {
          await _sendTokenToBackend(_fcmToken!);
        }

        // Handle token refresh
        _messaging.onTokenRefresh.listen((newToken) {
          print('FCM Token refreshed');
          _fcmToken = newToken;
          _sendTokenToBackend(newToken);
        });

        // Set up message handlers
        _setupMessageHandlers();
      } else {
        print('Notification permission denied');
      }
    } catch (e) {
      print('Firebase initialization error: $e');
    }
  }

  /// Initialize flutter_local_notifications plugin
  Future<void> _initializeLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const initSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create the notification channel on Android 8+
    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(_orderChannel);
    }
  }

  /// Handle local notification tap
  void _onNotificationTapped(NotificationResponse response) {
    if (response.payload != null) {
      try {
        final data = jsonDecode(response.payload!) as Map<String, dynamic>;
        final type = data['type'] ?? '';
        print('User tapped notification: $type');

        _navigateByType(type, data);
      } catch (e) {
        print('Failed to parse notification payload: $e');
      }
    }
  }

  /// Show a local notification (for foreground FCM messages)
  Future<void> _showLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'order_updates',
      'Order Updates',
      channelDescription: 'Notifications for order status updates',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000, // unique ID
      title,
      body,
      notificationDetails,
      payload: data != null ? jsonEncode(data) : null,
    );
  }

  /// Send FCM token to backend notification service
  Future<void> _sendTokenToBackend(String token) async {
    try {
      final apiService = ApiService();
      final url =
          'https://notification-service.jollypebble-ca99e9c1.westus2.azurecontainerapps.io/v1/devices/register';

      print('Sending FCM token to backend...');

      final response = await apiService.post(
        url,
        {
          'fcm_token': token,
          'platform': 'android',
          'app_version': '1.0.0',
        },
        requiresAuth: true,
      );

      print('FCM token registered: $response');
    } catch (e) {
      print('Failed to register FCM token: $e');
    }
  }

  /// Set up handlers for different message states
  void _setupMessageHandlers() {
    // Handle messages when app is in foreground - show local notification
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Foreground message received');
      print('Title: ${message.notification?.title}');
      print('Body: ${message.notification?.body}');
      print('Data: ${message.data}');

      // Show local notification so the user actually sees it
      _showLocalNotification(
        title: message.notification?.title ?? 'ScanGas',
        body: message.notification?.body ?? '',
        data: message.data,
      );

      _handleMessage(message);
    });

    // Handle messages when app is in background but opened from notification
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('Notification opened app from background');
      print('Data: ${message.data}');

      _handleNotificationTap(message);
    });

    // Check if app was opened from a terminated state via notification
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('App opened from terminated state via notification');
        print('Data: ${message.data}');

        _handleNotificationTap(message);
      }
    });
  }

  /// Handle incoming message (foreground) - trigger UI updates
  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] ?? '';

    print('Message type: $type');

    switch (type) {
      case 'driver_assigned':
      case 'driver.assigned':
        print('Driver assigned to order ${data['order_id']}');
        break;
      case 'driver_arrived':
      case 'driver.nearby':
        print('Driver arrived at delivery location');
        break;
      case 'payment_confirmed':
      case 'payment.success':
        print('Payment confirmed for order ${data['order_id']}');
        break;
      case 'order_completed':
      case 'order.delivered':
        print('Order ${data['order_id']} completed');
        break;
      default:
        print('Notification type: $type');
    }
  }

  /// Handle notification tap (background/terminated)
  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] ?? '';

    print('User tapped notification: $type');
    _navigateByType(type, data);
  }

  /// Navigate to appropriate screen based on notification type
  void _navigateByType(String type, Map<String, dynamic> data) {
    switch (type) {
      case 'driver_assigned':
      case 'driver_arrived':
      case 'driver.assigned':
      case 'driver.nearby':
        final orderId = data['order_id'];
        print('Navigate to tracking screen for order: $orderId');
        // TODO: Navigator.pushNamed(context, '/tracking', arguments: orderId);
        break;
      case 'payment_confirmed':
      case 'order_completed':
      case 'payment.success':
      case 'order.delivered':
        final orderId = data['order_id'];
        print('Navigate to order details: $orderId');
        // TODO: Navigator.pushNamed(context, '/order-details', arguments: orderId);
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
        final url =
            'https://notification-service.jollypebble-ca99e9c1.westus2.azurecontainerapps.io/v1/devices/unregister';

        await apiService.post(
          url,
          {'fcm_token': _fcmToken},
          requiresAuth: true,
        );

        print('FCM token unregistered');
      } catch (e) {
        print('Failed to unregister FCM token: $e');
      }
    }
  }
}

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Initialize Firebase if not already initialized
  await Firebase.initializeApp();

  print('Background message received');
  print('Title: ${message.notification?.title}');
  print('Body: ${message.notification?.body}');
  print('Data: ${message.data}');
}
