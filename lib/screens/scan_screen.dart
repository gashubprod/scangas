import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  bool _isScanning = true;
  bool _cameraPermissionGranted = false;
  late AnimationController _animationController;
  late Animation<double> _bounce;

  @override
  void initState() {
    super.initState();
    _requestPermission();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _bounce = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  Future<void> _requestPermission() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      setState(() => _cameraPermissionGranted = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Camera permission denied")),
      );
    }
  }

  void _onQRViewCreated(QRViewController ctrl) {
    controller = ctrl;
    controller!.scannedDataStream.listen((scanData) async {
      if (_isScanning) {
        _isScanning = false;
        HapticFeedback.mediumImpact();
        log('Scanned: ${scanData.code}');
        Navigator.pushNamed(context, '/confirm', arguments: scanData.code);
      }
    });
  }

  @override
  void dispose() {
    controller?.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double cutOutSize = MediaQuery.of(context).size.width * 0.7;
    final double scannerTopOffset = MediaQuery.of(context).size.height * 0.35;

    return Scaffold(
      backgroundColor: Colors.black, // Set scaffold background to black
      body: _cameraPermissionGranted
          ? Stack(
              children: [
                // Camera view full screen
                QRView(
                  key: qrKey,
                  onQRViewCreated: _onQRViewCreated,
                  overlay: QrScannerOverlayShape(
                    borderColor: Colors.deepOrange,
                    borderRadius: 12,
                    borderLength: 24,
                    borderWidth: 6,
                    cutOutSize: cutOutSize,
                    cutOutBottomOffset: -80,
                  ),
                ),

                // Foreground UI
                SafeArea(
                  child: Column(
                    children: [
                      const SizedBox(height: 16),

                      // Animated "Welcome"
                      AnimatedBuilder(
                      animation: _bounce,
                      builder: (context, child) {
                        return Transform.translate(
                        offset: Offset(0, -_bounce.value),
                        child: const Text(
                          "Welcome to ScanGas!",
                          style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                          ),
                        ),
                        );
                      },
                      ),

                      const SizedBox(height: 16),

                      Image.asset('assets/mascot.png', height: 100),

                      const SizedBox(height: 10),

                      // Animated Gassy box
                      AnimatedBuilder(
                      animation: _bounce,
                      builder: (context, child) {
                        return Transform.scale(
                        scale: 1 + (_bounce.value / 150), // reduced bounce
                        child: Transform.translate(
                          offset: Offset(0, _bounce.value),
                          child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 30),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            "Hey there! I'm Gassy😎, Need a refill🙃 Show me the QR I’ll handle the gas😉",
                            style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                            ),
                            textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        );
                      },
                      ),
                    ],
                  ),
                ),

                // Cancel button at bottom
                Positioned(
                  bottom: 40,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                      label: const Text("Cancel"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepOrange,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange),
            ),
    );
  }
}
