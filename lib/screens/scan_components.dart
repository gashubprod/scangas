import 'package:flutter/material.dart';
import 'package:vibration/vibration.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class GassyMascotWidget extends StatelessWidget {
  const GassyMascotWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/gassy.png',
      height: 180,
    );
  }
}

class ScanInstructionWidget extends StatelessWidget {
  const ScanInstructionWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        Text(
          '👋 Hey there, I’m Gassy!',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'Show me the QR — I’ll handle the gas.',
          style: TextStyle(
            fontSize: 18,
          ),
        ),
      ],
    );
  }
}

class ScanBoxWidget extends StatelessWidget {
  const ScanBoxWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 250,
      width: 250,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.orange, width: 3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Center(
        child: Text(
          '📷 Scan QR Here',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

class PlaceFreshOrderButton extends StatelessWidget {
  const PlaceFreshOrderButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {
        Vibration.vibrate(duration: 100);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Starting a fresh order...")),
        );
      },
      icon: const Icon(Icons.add_shopping_cart),
      label: const Text("Place a Fresh Order"),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

class QRScannerWidget extends StatelessWidget {
  final Function(String) onDetect;

  const QRScannerWidget({super.key, required this.onDetect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 300,
      width: 300,
      child: MobileScanner(
        controller: MobileScannerController(),
        onDetect: (barcode, args) {
          final String? code = barcode.rawValue;
          if (code != null) {
            onDetect(code);
          }
        },
      ),
    );
  }
}
