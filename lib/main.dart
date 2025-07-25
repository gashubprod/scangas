import 'package:flutter/material.dart';
import 'screens/sign_up_screen.dart'; // ✅ Corrected
import 'screens/otp_screen.dart';
import 'screens/confirm_order_screen.dart' as confirm_order;
import 'screens/driver_tracking_screen.dart';
import 'screens/payment_screen.dart';
import 'screens/receipt_screen.dart';
import 'screens/order_history_screen.dart';
import 'screens/scan_screen.dart';

void main() {
  runApp(const ScanGasApp());
}

class ScanGasApp extends StatelessWidget {
  const ScanGasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ScanGas',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
      ),
      home: const SignUpScreen(), // 👈 Starts here directly
      routes: {
        '/signup': (context) => const SignUpScreen(),
        '/otp': (context) => const OtpScreen(),
        '/scan': (context) => const ScanScreen(),
        '/confirm_order': (context) => const confirm_order.ConfirmOrderScreen(),
        '/track': (context) => const DriverTrackingScreen(),
        '/payment': (context) => const ConfirmPaymentScreen(
              cylinderImage: '', // TODO: Provide actual cylinder image URL/path
              cylinderSize: '',  // TODO: Provide actual cylinder size
              price: 0.0,        // TODO: Provide actual price
              deliveryFee: 0.0,  // TODO: Provide actual delivery fee
            ),
        '/receipt': (context) => ReceiptScreen(
              gasType: '', // TODO: Provide actual gas type
              gasWeight: '0.0', // TODO: Provide actual gas weight as String
              gasImage: '', // TODO: Provide actual gas image URL/path
              price: 0.0, // TODO: Provide actual price
              deliveryFee: 0.0, // TODO: Provide actual delivery fee
              total: 0.0, // TODO: Provide actual total
              orderDate: DateTime.now(), // TODO: Provide actual order date
            ),
        '/order-history': (context) => const OrderHistoryScreen(),
      },
    );
  }
}
