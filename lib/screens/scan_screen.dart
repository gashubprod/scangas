import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';
import 'dart:async';
import 'fresh_order_screen.dart';
import 'order_history_screen.dart';
import 'package:geolocator/geolocator.dart';

// Import ConfirmOrderScreen from its own file
import 'confirm_order_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  MobileScannerController cameraController = MobileScannerController(
    formats: [BarcodeFormat.qrCode],
  );
  bool _isScanning = true;
  bool _isProcessing = false;
  bool _isTorchOn = false;
  Timer? _scanFailTimer;
  Timer? _processingTimer;
  String _gassyMessage =
      '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
  bool _showMessage = true;
  bool _showWelcomeMessage = true;

  @override
  void initState() {
    super.initState();
    _checkAndRequestLocation();
    Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _showWelcomeMessage = false;
        });
        _startScanFailTimer();
      }
    });
  }

  Future<void> _checkAndRequestLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await _showLocationDialog();
      // Do NOT show again after returning from settings
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        await _showPermissionDialog();
        return;
      }
    }

    // Optionally, get the user's location here
    if (serviceEnabled &&
        (permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always)) {
      try {
        await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high);
      } catch (e) {
        debugPrint('Failed to get location: $e');
      }
    }
  }

  Future<void> _showLocationDialog() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        backgroundColor: const Color(0xFFFFE0B2), // Darker orange background
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF57C00), // Darker orange
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF57C00).withOpacity(0.18),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.location_on,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Location Required',
              style: TextStyle(
                color: Color(0xFF333333),
                fontWeight: FontWeight.w800,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        content: const Text(
          'Please enable location services to continue using ScanGas.',
          style: TextStyle(
            color: Color(0xFFF57C00), // Darker orange for highlight
            fontWeight: FontWeight.w600,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Geolocator.openLocationSettings();
              Navigator.of(context).pop();
              // After returning, re-check location status and hide message if enabled
              Future.delayed(const Duration(milliseconds: 500), () async {
                bool serviceEnabled =
                    await Geolocator.isLocationServiceEnabled();
                if (serviceEnabled && mounted) {
                  setState(() {
                    _showMessage = false;
                  });
                }
              });
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xFFF57C00), // Darker orange button
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text(
              'Open Settings',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPermissionDialog() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Permission Required'),
        content: const Text(
            'ScanGas needs location permission to continue. Please allow location access.'),
        actions: [
          TextButton(
            onPressed: () async {
              await Geolocator.openAppSettings();
              Navigator.of(context).pop();
            },
            child: const Text('Open App Settings'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    cameraController.dispose();
    _scanFailTimer?.cancel();
    _processingTimer?.cancel();
    super.dispose();
  }

  void _startScanFailTimer() {
    _scanFailTimer?.cancel();
    _scanFailTimer = Timer(const Duration(seconds: 7), () {
      if (_isScanning && !_isProcessing) {
        _showScanFailMessage();
      }
    });
  }

  void _showScanFailMessage() {
    setState(() {
      _gassyMessage = "Please try scanning in better light 💡";
      _showMessage = true;
    });

    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _gassyMessage =
              '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
          _showMessage = true;
        });
        _startScanFailTimer();
      }
    });
  }

  void _onQRCodeDetected(BarcodeCapture capture) {
    if (_isProcessing || !_isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;
    debugPrint('=== QR CODE DETECTION DEBUG ===');
    debugPrint('Barcodes count: ${barcodes.length}');

    if (barcodes.isEmpty) {
      debugPrint('No barcodes found in capture');
      return;
    }

    final List<Barcode> qrCodes = barcodes
        .where((barcode) => barcode.format == BarcodeFormat.qrCode)
        .toList();

    debugPrint('QR codes count after filtering: ${qrCodes.length}');

    if (qrCodes.isEmpty) {
      debugPrint('No QR codes found, ignoring other barcode formats');
      return;
    }

    final Barcode firstQRCode = qrCodes.first;
    debugPrint('QR Code type: ${firstQRCode.type}');
    debugPrint('QR Code format: ${firstQRCode.format}');
    debugPrint('Raw value: "${firstQRCode.rawValue}"');
    debugPrint('Display value: "${firstQRCode.displayValue}"');

    String? qrCode = firstQRCode.rawValue ??
        firstQRCode.displayValue ??
        firstQRCode.url?.url;

    debugPrint('Final QR code value: "$qrCode"');
    debugPrint('QR code is null: ${qrCode == null}');
    debugPrint('QR code is empty: ${qrCode?.isEmpty ?? true}');

    if (qrCode == null || qrCode.isEmpty) {
      debugPrint('QR code is null or empty, ignoring...');
      return;
    }

    qrCode = qrCode.trim();
    if (qrCode.isEmpty) {
      debugPrint('QR code is only whitespace, ignoring...');
      return;
    }

    debugPrint('Processing valid QR code: "$qrCode"');

    setState(() {
      _isProcessing = true;
      _isScanning = false;
      _showMessage = false;
    });

    _scanFailTimer?.cancel();

    _processingTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _isProcessing) {
        debugPrint('Processing timeout - resetting scan state');
        _resetScanning();
        _showErrorMessage('Navigation failed. Please try again.');
      }
    });

    _vibrate();

    Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        _navigateToConfirmOrder(qrCode!);
      }
    });
  }

  void _navigateToConfirmOrder(String qrCode) {
    try {
      debugPrint('=== NAVIGATION DEBUG ===');
      debugPrint('Navigating to confirm order with QR: "$qrCode"');
      debugPrint('QR code length: ${qrCode.length}');
      debugPrint('QR code is empty: ${qrCode.isEmpty}');

      if (qrCode.isEmpty) {
        debugPrint('QR code is empty, cannot navigate');
        if (mounted) {
          _resetScanning();
          _showErrorMessage('Invalid QR code. Please try again.');
        }
        return;
      }

      _processingTimer?.cancel();

      debugPrint('About to navigate with QR code: "$qrCode"');

      // Use the imported ConfirmOrderScreen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ConfirmOrderScreen(qrCode: qrCode),
        ),
      ).then((result) {
        debugPrint('Navigation completed successfully');
        if (mounted) {
          _resetScanning();
        }
      }).catchError((error) {
        debugPrint('Navigation error: $error');
        if (mounted) {
          _resetScanning();
          _showErrorMessage('Failed to proceed. Please try again.');
        }
        return null;
      });
    } catch (e) {
      debugPrint('Navigation exception: $e');
      if (mounted) {
        _resetScanning();
        _showErrorMessage('Failed to proceed. Please try again.');
      }
    }
  }

  void _navigateToFreshOrder() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PlaceFreshOrderScreen()),
    );
  }

  void _navigateToOrderHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OrderHistoryScreen()),
    );
  }

  void _goBack() {
    Navigator.pop(context);
  }

  void _toggleTorch() async {
    try {
      await cameraController.toggleTorch();
      setState(() {
        _isTorchOn = !_isTorchOn;
      });
    } catch (e) {
      debugPrint('Torch toggle failed: $e');
    }
  }

  void _showErrorMessage(String message) {
    setState(() {
      _gassyMessage = message;
      _showMessage = true;
    });

    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _gassyMessage =
              '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
          _showMessage = true;
        });
        _startScanFailTimer();
      }
    });
  }

  void _vibrate() async {
    try {
      bool? hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(duration: 100);
      } else {
        HapticFeedback.lightImpact();
      }
    } catch (e) {
      HapticFeedback.lightImpact();
      debugPrint('Vibration failed: $e');
    }
  }

  void _resetScanning() {
    _processingTimer?.cancel();
    setState(() {
      _isScanning = true;
      _isProcessing = false;
      _gassyMessage =
          '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
      _showMessage = true;
      _showWelcomeMessage = false;
    });
    _startScanFailTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDF4EC), // Updated background
      extendBodyBehindAppBar: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeight = constraints.maxHeight;
            final availableWidth = constraints.maxWidth;
            final isSmallScreen = availableHeight < 700;

            final topNavHeight = 60.0;
            final bottomButtonHeight = isSmallScreen ? 48.0 : 56.0;
            final bottomSpacing = isSmallScreen ? 16.0 : 24.0;
            final horizontalPadding = (availableWidth * 0.06).clamp(16.0, 32.0);

            final safeBottomPadding = bottomSpacing + 10.0;
            final remainingHeight = availableHeight -
                topNavHeight -
                bottomButtonHeight -
                safeBottomPadding;

            final scannerSectionHeight = remainingHeight * 0.5;
            final mascotSectionHeight = remainingHeight * 0.5;

            final gassySize = (mascotSectionHeight * 0.55).clamp(100.0, 160.0);
            final scannerSize =
                (scannerSectionHeight * 0.65).clamp(180.0, 280.0);

            return Column(
              children: [
                // Top navigation bar
                Container(
                  height: topNavHeight,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white, // Card/Container
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 15,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _goBack,
                            child: const Icon(
                              Icons.arrow_back_ios_new,
                              color: Color(0xFF333333), // Headings
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),

                // Mascot section
                Container(
                  height: mascotSectionHeight,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: gassySize,
                        height: gassySize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 30,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/gassy.png',
                          width: gassySize,
                          height: gassySize,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              width: gassySize,
                              height: gassySize,
                              decoration: BoxDecoration(
                                color: const Color(0xFF00AE04)
                                    .withOpacity(0.3), // Highlight
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.propane_tank,
                                color: Colors.white,
                                size: gassySize * 0.5,
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: isSmallScreen ? 12.0 : 16.0),
                      Flexible(
                        child: Center(
                          child: _showMessage
                              ? Text(
                                  _gassyMessage,
                                  style: TextStyle(
                                    color: const Color(0xFF333333), // Headings
                                    fontSize: isSmallScreen ? 14 : 16,
                                    fontWeight: FontWeight.w600,
                                    height: 1.4,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),

                // Camera section
                Container(
                  height: scannerSectionHeight - 8.0,
                  margin: EdgeInsets.fromLTRB(
                      horizontalPadding, 0, horizontalPadding, 8.0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF00AE04), // Highlight
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00AE04).withOpacity(0.18),
                        blurRadius: 30,
                        offset: const Offset(0, 15),
                        spreadRadius: 2,
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      children: [
                        SizedBox.expand(
                          child: MobileScanner(
                            controller: cameraController,
                            onDetect: _onQRCodeDetected,
                          ),
                        ),
                        Center(
                          child: ScanOverlay(size: scannerSize),
                        ),
                        Positioned(
                          top: 16,
                          right: 16,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: _toggleTorch,
                                child: Icon(
                                  _isTorchOn
                                      ? Icons.flashlight_on
                                      : Icons.flashlight_off,
                                  color: _isTorchOn
                                      ? const Color(0xFF00AE04) // Highlight
                                      : Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_isProcessing)
                          Container(
                            color: Colors.black.withOpacity(0.7),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          Color(0xFF00AE04), // Highlight
                                        ),
                                        strokeWidth: 4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Processing QR Code...',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isSmallScreen ? 16 : 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Bottom navigation buttons
                Container(
                  height: bottomButtonHeight,
                  margin: EdgeInsets.fromLTRB(horizontalPadding, 4.0,
                      horizontalPadding, safeBottomPadding - 10.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: bottomButtonHeight,
                          decoration: BoxDecoration(
                            color: Colors.white, // Card/Container
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF00AE04).withOpacity(0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _navigateToFreshOrder,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  const Color(0xFF00AE04), // Primary Button
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: Text(
                              'Fresh Order',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isSmallScreen ? 15 : 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Container(
                          height: bottomButtonHeight,
                          decoration: BoxDecoration(
                            color: Colors.white, // Card/Container
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF00AE04).withOpacity(0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _navigateToOrderHistory,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  const Color(0xFF00AE04), // Primary Button
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: Text(
                              'Order History',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isSmallScreen ? 15 : 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class ScanOverlay extends StatelessWidget {
  final double size;

  const ScanOverlay({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF00AE04).withOpacity(0.5), // Highlight
          width: 2,
        ),
      ),
      child: Stack(
        children: [
          // Corner indicators
          ...List.generate(4, (index) {
            return Positioned(
              top: index < 2 ? 8 : null,
              bottom: index >= 2 ? 8 : null,
              left: index % 2 == 0 ? 8 : null,
              right: index % 2 == 1 ? 8 : null,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border(
                    top: index < 2
                        ? const BorderSide(color: Color(0xFF00AE04), width: 3)
                        : BorderSide.none,
                    bottom: index >= 2
                        ? const BorderSide(color: Color(0xFF00AE04), width: 3)
                        : BorderSide.none,
                    left: index % 2 == 0
                        ? const BorderSide(color: Color(0xFF00AE04), width: 3)
                        : BorderSide.none,
                    right: index % 2 == 1
                        ? const BorderSide(color: Color(0xFF00AE04), width: 3)
                        : BorderSide.none,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00AE04).withOpacity(0.18),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            );
          }),
          // Animated scanning line
          _ScanningLine(size: size),
        ],
      ),
    );
  }
}

class _ScanningLine extends StatefulWidget {
  final double size;

  const _ScanningLine({required this.size});

  @override
  State<_ScanningLine> createState() => _ScanningLineState();
}

class _ScanningLineState extends State<_ScanningLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
    _animationController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final linePosition = 16 + (_animation.value * (widget.size - 48));
        return Positioned(
          top: linePosition,
          left: 16,
          right: 16,
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(1),
              gradient: const LinearGradient(
                colors: [
                  Colors.transparent,
                  Color(0xFF00AE04), // Highlight
                  Color(0xFF00AE04), // Highlight
                  Colors.transparent,
                ],
                stops: [0.0, 0.3, 0.7, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00AE04).withOpacity(0.5),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
