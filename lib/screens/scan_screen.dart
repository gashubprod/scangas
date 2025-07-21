import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';
import 'dart:async';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  MobileScannerController cameraController = MobileScannerController();
  bool _isScanning = true;
  bool _isProcessing = false;
  bool _isTorchOn = false;
  Timer? _scanFailTimer;
  Timer? _processingTimer;
  String _gassyMessage = '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
  bool _showMessage = true;
  bool _showWelcomeMessage = true;

  @override
  void initState() {
    super.initState();
    
    // Show welcome message initially, then start scanning timer
    Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _showWelcomeMessage = false;
        });
        _startScanFailTimer();
      }
    });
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
          _gassyMessage = '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
          _showMessage = true;
        });
        _startScanFailTimer();
      }
    });
  }

  void _onQRCodeDetected(BarcodeCapture capture) {
    if (_isProcessing || !_isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String qrCode = barcodes.first.rawValue ?? '';
    if (qrCode.isEmpty) return;

    // Prevent multiple processing
    setState(() {
      _isProcessing = true;
      _isScanning = false;
      _showMessage = false;
    });

    // Cancel the fail timer
    _scanFailTimer?.cancel();

    // Add a safety timer to reset processing state if navigation fails
    _processingTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _isProcessing) {
        debugPrint('Processing timeout - resetting scan state');
        _resetScanning();
        _showErrorMessage('Navigation failed. Please try again.');
      }
    });

    // Vibrate the device
    _vibrate();

    // Navigate to confirm order screen after a short delay
    Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        _navigateToConfirmOrder(qrCode);
      }
    });
  }

  void _navigateToConfirmOrder(String qrCode) {
    try {
      debugPrint('Navigating to confirm order with QR: $qrCode');
      
      // Cancel the processing timer since we're navigating
      _processingTimer?.cancel();
      
      // Try navigation with error handling
      Navigator.pushReplacementNamed(
        context,
        '/confirm_order',
        arguments: {'qrCode': qrCode},
      ).catchError((error) {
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

  void _showErrorMessage(String message) {
    setState(() {
      _gassyMessage = message;
      _showMessage = true;
    });

    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _gassyMessage = '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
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
      _gassyMessage = '👋 Hi, I am Gassy!\nShow me the QR I\'ll handle the Gas 😎';
      _showMessage = true;
      _showWelcomeMessage = false;
    });
    _startScanFailTimer();
  }

  void _navigateToFreshOrder() {
    Navigator.pushNamed(context, '/fresh_order');
  }

  void _navigateToOrderHistory() {
    Navigator.pushNamed(context, '/order_history');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8F4FD),
      extendBodyBehindAppBar: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeight = constraints.maxHeight;
            final availableWidth = constraints.maxWidth;
            final isSmallScreen = availableHeight < 700;
            
            // Fixed dimensions to prevent overflow
            final topNavHeight = 60.0;
            final bottomButtonHeight = isSmallScreen ? 48.0 : 56.0;
            final bottomSpacing = isSmallScreen ? 16.0 : 24.0;
            final horizontalPadding = (availableWidth * 0.06).clamp(16.0, 32.0);
            
            // Calculate the remaining space after nav and buttons with extra padding for safety
            final safeBottomPadding = bottomSpacing + 10.0; // Extra padding to prevent overflow
            final remainingHeight = availableHeight - topNavHeight - bottomButtonHeight - safeBottomPadding;
            
            // Scanner takes exactly half of the remaining height
            final scannerSectionHeight = remainingHeight * 0.5;
            final mascotSectionHeight = remainingHeight * 0.5;
            
            // Increased mascot size and responsive scanner sizing
            final gassySize = (mascotSectionHeight * 0.55).clamp(100.0, 160.0); // Increased from 0.4 to 0.55
            final scannerSize = (scannerSectionHeight * 0.65).clamp(180.0, 280.0); // Slightly reduced to fit better

            return Column(
              children: [
                // Top navigation bar - Fixed height
                Container(
                  height: topNavHeight,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Row(
                    children: [
                      // Back button
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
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
                              color: Color(0xFF2C3E50),
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),

                // Mascot section - Half of remaining height
                Container(
                  height: mascotSectionHeight,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Gassy mascot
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
                                color: const Color(0xFFFF7B2F).withOpacity(0.3),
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

                      // Message area
                      Flexible(
                        child: Center(
                          child: _showMessage ? Text(
                            _gassyMessage,
                            style: TextStyle(
                              color: const Color(0xFF2C3E50),
                              fontSize: isSmallScreen ? 14 : 16,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ) : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),

                // Camera section - Half of remaining height with safe margins
                Container(
                  height: scannerSectionHeight - 8.0, // Reduced height to prevent overflow
                  margin: EdgeInsets.fromLTRB(
                    horizontalPadding, 
                    0, 
                    horizontalPadding, 
                    8.0 // Reduced margin
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFFF7B2F),
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF7B2F).withOpacity(0.2),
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
                        // Camera view
                        SizedBox.expand(
                          child: MobileScanner(
                            controller: cameraController,
                            onDetect: _onQRCodeDetected,
                          ),
                        ),

                        // Scanning overlay
                        Center(
                          child: ScanOverlay(size: scannerSize),
                        ),

                        // Torch button with better styling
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
                                  _isTorchOn ? Icons.flashlight_on : Icons.flashlight_off,
                                  color: _isTorchOn 
                                      ? const Color(0xFFFF7B2F) 
                                      : Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Processing indicator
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
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFF7B2F),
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

                // Bottom navigation buttons with safe spacing
                Container(
                  height: bottomButtonHeight,
                  margin: EdgeInsets.fromLTRB(
                    horizontalPadding, 
                    4.0, // Reduced top margin
                    horizontalPadding, 
                    safeBottomPadding - 10.0 // Use calculated safe padding
                  ),
                  child: Row(
                    children: [
                      // Fresh Order button
                      Expanded(
                        child: Container(
                          height: bottomButtonHeight,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4A90E2), Color(0xFF357ABD)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4A90E2).withOpacity(0.4),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _navigateToFreshOrder,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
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

                      // Order History button
                      Expanded(
                        child: Container(
                          height: bottomButtonHeight,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4A90E2), Color(0xFF357ABD)],
                                begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4A90E2).withOpacity(0.4),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _navigateToOrderHistory,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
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
          color: Colors.white.withOpacity(0.5),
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
                        ? const BorderSide(color: Color(0xFFFF7B2F), width: 3)
                        : BorderSide.none,
                    bottom: index >= 2
                        ? const BorderSide(color: Color(0xFFFF7B2F), width: 3)
                        : BorderSide.none,
                    left: index % 2 == 0
                        ? const BorderSide(color: Color(0xFFFF7B2F), width: 3)
                        : BorderSide.none,
                    right: index % 2 == 1
                        ? const BorderSide(color: Color(0xFFFF7B2F), width: 3)
                        : BorderSide.none,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF7B2F).withOpacity(0.3),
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
                  Color(0xFFFF7B2F),
                  Color(0xFFFF7B2F),
                  Colors.transparent,
                ],
                stops: [0.0, 0.3, 0.7, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF7B2F).withOpacity(0.5),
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