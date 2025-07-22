import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';

class ConfirmOrderScreen extends StatefulWidget {
  final String? qrCode;

  const ConfirmOrderScreen({
    super.key,
    this.qrCode,
  });

  @override
  State<ConfirmOrderScreen> createState() => _ConfirmOrderScreenState();
}

class _ConfirmOrderScreenState extends State<ConfirmOrderScreen>
    with TickerProviderStateMixin {
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _productData;
  late AnimationController _slideController;
  late AnimationController _fadeController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _processQRCode();
  }

  void _setupAnimations() {
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
  }

  void _processQRCode() {
    if (widget.qrCode == null || widget.qrCode!.isEmpty) {
      setState(() {
        _errorMessage = 'No QR code provided';
      });
      return;
    }

    debugPrint('ConfirmOrderScreen initialized with QR: ${widget.qrCode}');
    setState(() {
      _isLoading = true;
    });

    // Simulate processing and parse QR code data
    Timer(const Duration(seconds: 1), () {
      if (mounted) {
        _parseQRCodeData();
        setState(() {
          _isLoading = false;
        });
        _slideController.forward();
        _fadeController.forward();
      }
    });
  }

  void _parseQRCodeData() {
    try {
      // Try to parse as JSON first
      final Map<String, dynamic> data = jsonDecode(widget.qrCode!);
      // Remove any location from QR data - we'll use device location instead
      data.remove('location');
      setState(() {
        _productData = data;
      });
    } catch (e) {
      // If not JSON, try to extract from string format
      String qrData = widget.qrCode!.toLowerCase();

      // Example parsing for "progas 6kg" or similar formats
      Map<String, dynamic> parsedData = {};

      if (qrData.contains('progas')) {
        parsedData['brand'] = 'ProGas';
        if (qrData.contains('6kg') || qrData.contains('6 kg')) {
          parsedData['weight'] = '6kg';
          parsedData['price'] = 1500.00;
        } else if (qrData.contains('13kg') || qrData.contains('13 kg')) {
          parsedData['weight'] = '13kg';
          parsedData['price'] = 2000.00;
        }
      } else if (qrData.contains('sangas')) {
        parsedData['brand'] = 'SanGas';
        if (qrData.contains('6kg') || qrData.contains('6 kg')) {
          parsedData['weight'] = '6kg';
          parsedData['price'] = 1600.00;
        } else if (qrData.contains('13kg') || qrData.contains('13 kg')) {
          parsedData['weight'] = '13kg';
          parsedData['price'] = 2100.00;
        }
      }

      // Default fallback
      if (parsedData.isEmpty) {
        parsedData = {
          'brand': 'ProGas',
          'weight': '6kg',
          'price': 1500.00,
        };
      }

      setState(() {
        _productData = parsedData;
      });
    }

    // Always use device location instead of QR location
    _setDeviceLocation();
  }

  void _setDeviceLocation() {
    // Use device's current location - you can integrate with geolocator package
    // For now, using Nairobi as the base location
    if (_productData != null) {
      setState(() {
        _productData!['location'] = 'Nairobi, Kenya'; // Device location
      });
    }
  }

  String _getImagePath() {
    if (_productData == null) return 'assets/progas_6kg.png';

    String brand = _productData!['brand']?.toString().toLowerCase() ?? 'progas';
    String weight = _productData!['weight']?.toString() ?? '6kg';

    return 'assets/${brand}_${weight}.png';
  }

  void _confirmOrder() {
    HapticFeedback.mediumImpact();
    debugPrint('Confirming order with QR: ${widget.qrCode}');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 40,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF7B2F).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  size: 50,
                  color: Color(0xFFFF7B2F),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Order Confirmed!',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Your ${_productData?['brand'] ?? 'Gas'} ${_productData?['weight'] ?? ''} order has been confirmed!',
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF7F8C8D),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF7B2F).withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _goBack() {
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _slideController.dispose();
    _fadeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final isKeyboardVisible = keyboardHeight > 0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: const Color(0xFFE8F4FD),
      body: SafeArea(
        child: Column(
          children: [
            // Custom App Bar - Fixed height
            Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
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
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Confirm Order',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),

            // Content - Scrollable to handle keyboard
            Expanded(
              child: _isLoading
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(40),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFF7B2F),
                                ),
                                strokeWidth: 3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Processing your order...',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 60,
                                color: Colors.red,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : SlideTransition(
                          position: _slideAnimation,
                          child: FadeTransition(
                            opacity: _fadeAnimation,
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: screenHeight -
                                        140 -
                                        keyboardHeight, // Account for appbar and padding
                                  ),
                                  child: IntrinsicHeight(
                                    child: Column(
                                      children: [
                                        const SizedBox(height: 16),

                                        // Product Card - Adaptive height
                                        Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.08),
                                                blurRadius: 30,
                                                offset: const Offset(0, 15),
                                              ),
                                              BoxShadow(
                                                color: const Color(0xFFFF7B2F)
                                                    .withOpacity(0.1),
                                                blurRadius: 40,
                                                offset: const Offset(0, 20),
                                              ),
                                            ],
                                          ),
                                          child: Padding(
                                            padding: EdgeInsets.all(
                                                isKeyboardVisible ? 16 : 20),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                // Product Image - Adaptive size
                                                Container(
                                                  width: isKeyboardVisible
                                                      ? 80
                                                      : 120,
                                                  height: isKeyboardVisible
                                                      ? 80
                                                      : 120,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFE8F4FD),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16),
                                                    border: Border.all(
                                                      color: const Color(
                                                              0xFFFF7B2F)
                                                          .withOpacity(0.2),
                                                      width: 2,
                                                    ),
                                                  ),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                    child: Image.asset(
                                                      _getImagePath(),
                                                      fit: BoxFit.contain,
                                                      errorBuilder: (context,
                                                          error, stackTrace) {
                                                        return Container(
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                    0xFFFF7B2F)
                                                                .withOpacity(
                                                                    0.1),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        14),
                                                          ),
                                                          child: Icon(
                                                            Icons.propane_tank,
                                                            size:
                                                                isKeyboardVisible
                                                                    ? 40
                                                                    : 60,
                                                            color: const Color(
                                                                0xFFFF7B2F),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),

                                                SizedBox(
                                                    height: isKeyboardVisible
                                                        ? 8
                                                        : 16),

                                                // Product Details - Adaptive font sizes
                                                Text(
                                                  _productData?['weight'] ??
                                                      '6kg',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 24
                                                        : 32,
                                                    fontWeight: FontWeight.w900,
                                                    color:
                                                        const Color(0xFF2C3E50),
                                                  ),
                                                ),

                                                Text(
                                                  'KSh ${_productData?['price']?.toStringAsFixed(0) ?? '1500'}',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 18
                                                        : 24,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        const Color(0xFF2C3E50),
                                                  ),
                                                ),

                                                const SizedBox(height: 4),

                                                Text(
                                                  _productData?['brand'] ??
                                                      'ProGas',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 14
                                                        : 18,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF7F8C8D),
                                                  ),
                                                ),

                                                SizedBox(
                                                    height: isKeyboardVisible
                                                        ? 6
                                                        : 12),

                                                // Free Delivery Badge - Smaller when keyboard is visible
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        isKeyboardVisible
                                                            ? 12
                                                            : 16,
                                                    vertical: isKeyboardVisible
                                                        ? 4
                                                        : 6,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    gradient:
                                                        const LinearGradient(
                                                      colors: [
                                                        Color(0xFF27AE60),
                                                        Color(0xFF2ECC71)
                                                      ],
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: const Color(
                                                                0xFF27AE60)
                                                            .withOpacity(0.3),
                                                        blurRadius: 12,
                                                        offset:
                                                            const Offset(0, 4),
                                                      ),
                                                    ],
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.local_shipping,
                                                        color: Colors.white,
                                                        size: isKeyboardVisible
                                                            ? 14
                                                            : 16,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        'FREE DELIVERY',
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize:
                                                              isKeyboardVisible
                                                                  ? 10
                                                                  : 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          letterSpacing: 0.5,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 12),

                                        // Location Card - Compact
                                        Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.all(
                                              isKeyboardVisible ? 12 : 16),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.05),
                                                blurRadius: 15,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width:
                                                    isKeyboardVisible ? 32 : 40,
                                                height:
                                                    isKeyboardVisible ? 32 : 40,
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFF7B2F)
                                                      .withOpacity(0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Icon(
                                                  Icons.location_on,
                                                  color:
                                                      const Color(0xFFFF7B2F),
                                                  size: isKeyboardVisible
                                                      ? 16
                                                      : 20,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  _productData?['location'] ??
                                                      '123 Main St, Nairobi',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 12
                                                        : 14,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF2C3E50),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(height: 12),

                                        // Note Input - Compact
                                        Container(
                                          height: isKeyboardVisible ? 40 : 50,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.05),
                                                blurRadius: 15,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          child: TextField(
                                            controller: _noteController,
                                            maxLines: 1,
                                            decoration: InputDecoration(
                                              hintText: 'Add a note (optional)',
                                              hintStyle: TextStyle(
                                                color: const Color(0xFF7F8C8D)
                                                    .withOpacity(0.7),
                                                fontSize:
                                                    isKeyboardVisible ? 12 : 14,
                                              ),
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                borderSide: BorderSide.none,
                                              ),
                                              filled: true,
                                              fillColor: Colors.transparent,
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical:
                                                    isKeyboardVisible ? 8 : 12,
                                              ),
                                            ),
                                            style: TextStyle(
                                              fontSize:
                                                  isKeyboardVisible ? 12 : 14,
                                              color: const Color(0xFF2C3E50),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 16),

                                        // Action Buttons - Compact
                                        Column(
                                          children: [
                                            Container(
                                              width: double.infinity,
                                              height:
                                                  isKeyboardVisible ? 44 : 52,
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xFFFF7B2F),
                                                    Color(0xFFFFA726)
                                                  ],
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        const Color(0xFFFF7B2F)
                                                            .withOpacity(0.4),
                                                    blurRadius: 20,
                                                    offset: const Offset(0, 10),
                                                  ),
                                                ],
                                              ),
                                              child: ElevatedButton(
                                                onPressed: _confirmOrder,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            24),
                                                  ),
                                                ),
                                                child: Text(
                                                  'Confirm Order',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: isKeyboardVisible
                                                        ? 16
                                                        : 18,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Container(
                                              width: double.infinity,
                                              height:
                                                  isKeyboardVisible ? 44 : 52,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFFF7B2F),
                                                  width: 2,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withOpacity(0.05),
                                                    blurRadius: 15,
                                                    offset: const Offset(0, 8),
                                                  ),
                                                ],
                                              ),
                                              child: ElevatedButton(
                                                onPressed: _goBack,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            24),
                                                  ),
                                                ),
                                                child: Text(
                                                  'Cancel',
                                                  style: TextStyle(
                                                    color:
                                                        const Color(0xFFFF7B2F),
                                                    fontSize: isKeyboardVisible
                                                        ? 16
                                                        : 18,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),

                                        const SizedBox(height: 20),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
