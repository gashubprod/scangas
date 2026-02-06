import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

// Core imports
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/services/api_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/order_service.dart';
import 'core/services/location_service.dart';
import 'core/services/firebase_service.dart';
import 'core/config/mapbox_config.dart';

// Provider imports
import 'providers/auth_provider.dart';
import 'providers/order_provider.dart';

// Screen imports
import 'screens/sign_up_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/fresh_order_screen.dart';
import 'screens/driver_tracking_screen.dart';
import 'screens/payment_screen.dart';
import 'screens/receipt_screen.dart';
import 'screens/order_history_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase (required for FCM)
  try {
    await Firebase.initializeApp();
    print('🔥 Firebase initialized successfully');

    // Register background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    print('❌ Firebase initialization failed: $e');
  }

  // Initialize Mapbox with access token
  MapboxOptions.setAccessToken(MapboxConfig.accessToken);

  // Initialize API service with stored token
  await ApiService().initialize();

  // Set up silent re-authentication callback
  final authService = AuthService();
  ApiService().setSilentReAuthCallback(() => authService.silentReAuthenticate());

  // Ensure we have a valid token (will silently re-auth if needed)
  await authService.ensureValidToken();

  // Initialize location service early for GPS-based delivery
  print('🚀 Initializing location service for GPS-based delivery...');
  final locationService = LocationService();
  await locationService.initialize();
  if (locationService.isInitialized) {
    print('✅ Location ready: ${locationService.currentAddress}');
  } else {
    print('⚠️ Location initialization deferred - will request permission on first order');
  }

  // Disable debug overflow indicators in debug mode
  debugPaintSizeEnabled = false;

  // Set preferred orientations
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(authService: AuthService())..initialize(),
        ),
        ChangeNotifierProvider(
          create: (_) => OrderProvider(orderService: OrderService()),
        ),
      ],
      child: const ScanGasApp(),
    ),
  );
}

class ScanGasApp extends StatelessWidget {
  const ScanGasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        // Determine initial screen based on authentication status
        final initialScreen = authProvider.isAuthenticated
            ? const ScanScreen()
            : const SignUpScreen();

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: AppConstants.appName,
          theme: AppTheme.lightTheme,
          home: initialScreen,
          routes: _buildRoutes(),
        );
      },
    );
  }
  
  Map<String, WidgetBuilder> _buildRoutes() {
    return {
      AppConstants.signUpRoute: (context) => const SignUpScreen(),
      AppConstants.otpRoute: (context) => const OtpScreen(),
      AppConstants.homeRoute: (context) => const ScanScreen(),
      AppConstants.freshOrderRoute: (context) => const PlaceFreshOrderScreen(),
      AppConstants.trackingRoute: (context) => const DriverTrackingScreen(),
      AppConstants.paymentRoute: (context) => const ConfirmPaymentScreen(
            cylinderImage: AppConstants.proGas6kgPath,
            cylinderSize: AppConstants.sampleGasWeight,
            price: AppConstants.samplePriceValue,
            deliveryFee: AppConstants.sampleDeliveryFee,
          ),
      AppConstants.receiptRoute: (context) => ReceiptScreen(
            orderId: 'sample-order-id',
            paymentId: 'sample-payment-id',
            totalAmount: AppConstants.sampleTotalPrice,
            subtotal: AppConstants.samplePriceValue,
            deliveryFee: AppConstants.sampleDeliveryFee,
            paymentMethod: 'cash',
            paidAt: DateTime.now(),
            productName: '${AppConstants.sampleGasType} ${AppConstants.sampleGasWeight}',
            quantity: 1,
            unitPrice: AppConstants.samplePriceValue,
          ),
      AppConstants.orderHistoryRoute: (context) => const OrderHistoryScreen(),
    };
  }
}
