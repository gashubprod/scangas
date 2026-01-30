import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:convert';
import 'driver_tracking_screen.dart';

// Core imports
import '../core/services/order_service.dart';
import '../core/services/api_service.dart';
import '../core/services/order_tracking_service.dart'; // ENTERPRISE UBER-LIKE TRACKING
import '../core/utils/intelligent_error_handler.dart';
import '../core/utils/snackbar_helper.dart';
import '../core/theme/app_colors.dart';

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

    // Get actual device location using GPS
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Show only one dialog to prompt user to enable location services
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enable Location'),
            content:
                const Text('Please turn on location services to continue.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Geolocator.openLocationSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
        setState(() {
          _productData?['location'] = 'Location services disabled';
        });
        return;
      }

      // Check permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _productData?['location'] = 'Location permission denied';
          });
          return;
        }
      }

      // If permanently denied, prompt to open app settings
      if (permission == LocationPermission.deniedForever) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Permission Required'),
            content: const Text(
                'Please enable location permission in app settings.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Geolocator.openAppSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
        setState(() {
          _productData?['location'] = 'Location permission permanently denied';
        });
        return;
      }

      // Get location automatically
      setState(() {
        _productData?['location'] = 'Getting your location...';
      });
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      await _convertCoordinatesToAddress(position);
    } catch (e) {
      setState(() {
        _productData?['location'] = 'Unable to get location';
      });
    }
  }

  // Show explanation dialog before requesting permission
  Future<bool> _showLocationPermissionExplanation() async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7B2F).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.location_on,
                    color: Color(0xFFFF7B2F),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Location Access',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2C3E50),
                  ),
                ),
              ],
            ),
            content: const Text(
              'We need access to your location to:\n\n'
              '• Show accurate delivery address\n'
              '• Calculate delivery time\n'
              '• Ensure smooth order processing\n\n'
              'Your location data is only used for delivery purposes and is not stored permanently.',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF7F8C8D),
                height: 1.5,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(
                  'Not Now',
                  style: TextStyle(
                    color: Color(0xFF7F8C8D),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text(
                    'Allow Access',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  // Show dialog when location services are disabled
  void _showLocationServiceDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.location_off, color: Colors.orange, size: 28),
            SizedBox(width: 12),
            Text(
              'Location Services Off',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
        content: const Text(
          'Please enable location services in your device settings to get accurate delivery information.',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF7F8C8D),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Geolocator.openLocationSettings();
              },
              child: const Text(
                'Open Settings',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show dialog when permission is denied
  void _showLocationDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.location_disabled, color: Colors.red, size: 28),
            SizedBox(width: 12),
            Text(
              'Location Access Denied',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
        content: const Text(
          'Without location access, we cannot provide accurate delivery information. You can manually enter your address or enable location access later.',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF7F8C8D),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _getCurrentLocation(); // Retry
            },
            child: const Text(
              'Try Again',
              style: TextStyle(
                color: Color(0xFFFF7B2F),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show dialog when permission is permanently denied
  void _showLocationPermanentlyDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.settings, color: Color(0xFFFF7B2F), size: 28),
            SizedBox(width: 12),
            Text(
              'Permission Required',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
        content: const Text(
          'Location permission has been permanently denied. Please enable it manually in your device settings:\n\n'
          '1. Go to App Settings\n'
          '2. Select Permissions\n'
          '3. Enable Location access',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF7F8C8D),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Geolocator.openAppSettings();
              },
              child: const Text(
                'Open Settings',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show error dialog with retry option
  void _showLocationErrorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red, size: 28),
            SizedBox(width: 12),
            Text(
              'Location Error',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
        content: const Text(
          'Unable to get your current location. Please check your internet connection and try again.',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF7F8C8D),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _getCurrentLocation(); // Retry
              },
              child: const Text(
                'Retry',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to convert coordinates to address
  Future<void> _convertCoordinatesToAddress(Position position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        String address = '';

        // Build address string
        if (place.street != null && place.street!.isNotEmpty) {
          address += '${place.street}, ';
        }
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          address += '${place.subLocality}, ';
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          address += '${place.locality}, ';
        }
        if (place.country != null && place.country!.isNotEmpty) {
          address += place.country!;
        }

        // Clean up the address string
        address = address.replaceAll(RegExp(r', $'), '');

        if (mounted && _productData != null) {
          setState(() {
            _productData!['location'] =
                address.isNotEmpty ? address : 'Current Location';
          });
        }
      } else {
        if (mounted && _productData != null) {
          setState(() {
            _productData!['location'] = 'Current Location';
          });
        }
      }
    } catch (e) {
      debugPrint('Error converting coordinates to address: $e');
      if (mounted && _productData != null) {
        setState(() {
          _productData!['location'] = 'Current Location';
        });
      }
    }
  }

  String _getImagePath() {
    if (_productData == null) return 'assets/progas_6kg.png';

    String brand = _productData!['brand']?.toString().toLowerCase() ?? 'progas';
    String weight = _productData!['weight']?.toString() ?? '6kg';

    return 'assets/${brand}_${weight}.png';
  }

  Future<void> _confirmOrder() async {
    if (_productData == null) {
      _showError('⚠️ No product data available. Please scan QR code again.');
      return;
    }

    HapticFeedback.mediumImpact();
    debugPrint('🛒 Placing real order with data: $_productData');
    
    _setLoading(true);

    // Get current location for delivery
    String deliveryAddress = await _getDeliveryAddress();

    // TODO: QR code ordering requires product_id lookup by brand+weight
    // This feature is temporarily disabled pending product lookup implementation
    _setLoading(false);

    _showError('QR code ordering is being updated. Please use the home screen to place orders.');
    Navigator.of(context).pop();
    return;

    // Create real order via API - OrderService now never throws exceptions
    // final orderService = OrderService();
    // final orderResponse = await orderService.createOrder(
    //   productId: productId, // TODO: Need to lookup product by brand+weight
    //   customerAddressId: addressId, // TODO: Need customer address
    //   quantity: 1,
    //   paymentMethod: 'CASH',
    //   deliveryNotes: _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
    //   urgencyLevel: 'normal',
    // );

    // Handle the response - OrderService guarantees this will never throw
    // if (orderResponse.success) {
    //   _handleOrderSuccess(orderResponse);
    // } else {
    //   _handleOrderFailure(orderResponse);
    // }
  }

  void _setLoading(bool loading) {
    if (mounted) {
      setState(() {
        _isLoading = loading;
      });
    }
  }

  Future<String> _getDeliveryAddress() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        return '${place.street}, ${place.locality}, ${place.country}';
      }
    } catch (e) {
      debugPrint('⚠️ Could not get location: $e');
    }
    return 'Current Location';
  }

  void _handleOrderSuccess(OrderResponse orderResponse) {
    debugPrint('✅ Order created successfully: ${orderResponse.message}');
    print('🚀 CRITICAL: _handleOrderSuccess called with order ID: ${orderResponse.order?.id}');

    // Show success message
    SnackBarHelper.showCustom(
      context,
      '🎉 Order placed successfully! ${orderResponse.message ?? ''}',
      backgroundColor: AppColors.universalSuccess,
      icon: Icons.check_circle,
      duration: const Duration(seconds: 4),
    );

    print('🚀 CRITICAL: About to call _navigateToTracking');
    // Navigate to tracking screen with backend order ID
    _navigateToTracking(orderResponse);
    print('🚀 CRITICAL: _navigateToTracking call completed');
  }

  void _handleOrderFailure(OrderResponse orderResponse) {
    debugPrint('❌ Order creation failed: ${orderResponse.message}');
    
    IntelligentErrorHandler.handleError(
      context,
      orderResponse.message ?? 'Failed to place order',
      errorContext: ErrorContext.orderCreation,
      onRetry: () => _confirmOrder(),
    );
  }

  void _navigateToTracking(OrderResponse orderResponse) {
    print('🔧 DEBUG: Navigation called with OrderResponse');
    print('🔧 DEBUG: OrderResponse.success = ${orderResponse.success}');
    print('🔧 DEBUG: OrderResponse.message = ${orderResponse.message}');
    print('🔧 DEBUG: OrderResponse.order = ${orderResponse.order}');
    print('🔧 DEBUG: OrderResponse.order?.id = ${orderResponse.order?.id}');

    // Extract order details from backend response
    final order = orderResponse.order;
    if (order == null) {
      debugPrint('❌ Error: Order data is null in response');
      _showError('Failed to get order details. Please try again.');
      return;
    }

    final String backendOrderId = order.id;
    final String? customerId = order.customerId;
    final String? vendorId = order.vendorId;

    print('✅ Using actual order data from backend:');
    print('   - Order ID: $backendOrderId');
    print('   - Customer ID: $customerId');
    print('   - Vendor ID: $vendorId');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DriverTrackingScreen(
          orderData: {
            'id': backendOrderId,
            'customer_id': customerId,
            'vendor_id': vendorId,
            'gasType': '${_productData!['brand']} Gas',
            'gasWeight': _productData!['weight']?.toString() ?? '6kg',
            'price': (_productData!['price'] ?? 0.0).toDouble(),
            'deliveryFee': 5000.0,
            'location': _productData!['location'] ?? 'Current Location',
            'date': DateTime.now(),
            'status': 'Confirmed',
            'notes': _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
          },
        ),
      ),
    );
  }

  void _showError(String message) {
    SnackBarHelper.showCustom(
      context,
      message,
      backgroundColor: AppColors.universalError,
      icon: Icons.warning,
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
      backgroundColor: const Color(0xFFEDF4EC), // Updated background
      body: SafeArea(
        child: Column(
          children: [
            // Custom App Bar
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
                          color: Color(0xFF333333), // Headings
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
                          color: Color(0xFF333333), // Headings
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),

            // Content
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
                                  Color(0xFF00AE04), // Highlight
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
                              color: Color(0xFF333333), // Headings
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
                                    minHeight:
                                        screenHeight - 140 - keyboardHeight,
                                  ),
                                  child: IntrinsicHeight(
                                    child: Column(
                                      children: [
                                        const SizedBox(height: 16),

                                        // Product Card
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
                                                color: const Color(0xFF00AE04)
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
                                                // Product Image
                                                Container(
                                                  width: isKeyboardVisible
                                                      ? 80
                                                      : 120,
                                                  height: isKeyboardVisible
                                                      ? 80
                                                      : 120,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFEDF4EC),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16),
                                                    border: Border.all(
                                                      color: const Color(
                                                              0xFF00AE04)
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
                                                                    0xFF00AE04)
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
                                                                0xFF00AE04), // Highlight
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

                                                // Product Details
                                                Text(
                                                  _productData?['weight'] ??
                                                      '6kg',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 24
                                                        : 32,
                                                    fontWeight: FontWeight.w900,
                                                    color: const Color(
                                                        0xFF333333), // Headings
                                                  ),
                                                ),

                                                Text(
                                                  'KSh ${_productData?['price']?.toStringAsFixed(0) ?? '1500'}',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 18
                                                        : 24,
                                                    fontWeight: FontWeight.w800,
                                                    color: const Color(
                                                        0xFF00AE04), // Price/Highlight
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
                                                    color: const Color(
                                                        0xFF666666), // Labels
                                                  ),
                                                ),

                                                SizedBox(
                                                    height: isKeyboardVisible
                                                        ? 6
                                                        : 12),

                                                // Free Delivery Badge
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
                                                    color:
                                                        const Color(0xFF00AE04),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: const Color(
                                                                0xFF00AE04)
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

                                        // Location Card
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
                                                  color: const Color(0xFF00AE04)
                                                      .withOpacity(0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Icon(
                                                  Icons.location_on,
                                                  color: const Color(
                                                      0xFF00AE04), // Highlight
                                                  size: isKeyboardVisible
                                                      ? 16
                                                      : 20,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  _productData?['location'] ??
                                                      'Getting location...',
                                                  style: TextStyle(
                                                    fontSize: isKeyboardVisible
                                                        ? 12
                                                        : 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(
                                                        0xFF333333), // Headings
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(height: 12),

                                        // Note Input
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
                                                color: const Color(0xFF666666)
                                                    .withOpacity(0.7), // Labels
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
                                              color: const Color(
                                                  0xFF333333), // Headings
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 16),

                                        // Action Buttons
                                        Column(
                                          children: [
                                            Container(
                                              width: double.infinity,
                                              height:
                                                  isKeyboardVisible ? 44 : 52,
                                              decoration: BoxDecoration(
                                                color: const Color(
                                                    0xFF00AE04), // Primary Button
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        const Color(0xFF00AE04)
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
                                                  color: const Color(
                                                      0xFF00AE04), // Highlight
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
                                                    color: const Color(
                                                        0xFF00AE04), // Highlight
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

                                        SizedBox(
                                            height: isKeyboardVisible ? 8 : 16),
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
