import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:scangas_fresh/widgets/scan_overlay.dart';
import 'confirm_order_screen.dart'; // Update this if path is different
import 'package:vibration/vibration.dart'; // Only used if you still want it; otherwise remove

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _isScanned = false;

  void _onDetect(BarcodeCapture capture) async {
    if (_isScanned) return;

    final Barcode? barcode = capture.barcodes.first;
    final String? code = barcode?.rawValue;

    if (code != null) {
      setState(() {
        _isScanned = true;
      });

      // 🔔 Your vibration logic here
      Vibration.hasVibrator().then((hasVibrator) {
        if (hasVibrator ?? false) {
          Vibration.vibrate();
        }
      });

      // ⏩ Proceed to confirm screen
      Future.delayed(const Duration(milliseconds: 500), () {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ConfirmOrderScreen()),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          MobileScanner(
        
            controller: MobileScannerController(
              facing: CameraFacing.back,
              detectionSpeed: DetectionSpeed.noDuplicates,
            ),
            onDetect: _onDetect,
          ),
          const ScanOverlay(),

          // Gassy & Text at top
          Positioned(
            top: 80,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Image.asset(
                  'assets/gassy.png', // ✅ Ensure this file exists!
                  height: 100,
                ),
                const SizedBox(height: 8),
                const Text(
                  "👋 Hi, Gassy here, show me the QR I’ll handle the gas",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    shadows: [
                      Shadow(blurRadius: 4, color: Colors.black45, offset: Offset(1, 1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
