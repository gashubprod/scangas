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
        '/payment': (context) => const PaymentScreen(),
        '/receipt': (context) => const ReceiptScreen(),
        '/order-history': (context) => const OrderHistoryScreen(),
        
      },
    );
  }
}
