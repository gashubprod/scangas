import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'order_status_screen.dart';

// Core imports
import '../core/services/product_service.dart';
import '../core/services/order_service.dart';
import '../core/services/address_service.dart';
import '../core/utils/intelligent_error_handler.dart';
import '../core/utils/snackbar_helper.dart';
import '../core/theme/app_colors.dart';

class PlaceFreshOrderScreen extends StatefulWidget {
  const PlaceFreshOrderScreen({Key? key}) : super(key: key);

  @override
  State<PlaceFreshOrderScreen> createState() => _PlaceFreshOrderScreenState();
}

class _PlaceFreshOrderScreenState extends State<PlaceFreshOrderScreen>
    with TickerProviderStateMixin {
  String? selectedBrandId;
  String? selectedSizeId;
  final TextEditingController addressController = TextEditingController();
  final TextEditingController notesController = TextEditingController();
  bool isLoadingLocation = false;
  bool isLoadingCatalog = true;
  bool isPlacingOrder = false;
  double? _deliveryLatitude;
  double? _deliveryLongitude;

  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  List<GasBrand> brands = [];
  List<CylinderSize> sizes = [];
  List<Product> products = [];
  
  final ProductService _productService = ProductService();
  final OrderService _orderService = OrderService();

  Product? get selectedProduct {
    if (selectedBrandId == null || selectedSizeId == null) return null;
    try {
      return products.firstWhere((p) => 
        p.brandId == selectedBrandId && p.sizeId == selectedSizeId);
    } catch (e) {
      return null;
    }
  }

  String get displayPrice {
    final product = selectedProduct;
    if (product != null) {
      return 'KES ${product.basePrice.toStringAsFixed(0)}';
    }
    return 'KES --';
  }

  String? get cylinderImagePath {
    final product = selectedProduct;
    return product?.imageUrl;
  }
  
  String _getBrandNameById(String brandId) {
    try {
      return brands.firstWhere((b) => b.id == brandId).name;
    } catch (e) {
      return 'Unknown Brand';
    }
  }
  
  String _getSizeNameById(String sizeId) {
    try {
      return sizes.firstWhere((s) => s.id == sizeId).name;
    } catch (e) {
      return 'Unknown Size';
    }
  }

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    _loadCatalogData();
    _fadeController.forward();
    _scaleController.forward();

    // Automatically capture GPS location on screen load (Uber-like experience)
    _autoCaptureGPS();
  }

  /// Automatically capture GPS location when screen loads (UBER-LIKE: Silent background capture)
  Future<void> _autoCaptureGPS() async {
    try {
      print('📍 Auto-capturing GPS location silently...');

      // Set address field to "My Location" immediately (no waiting)
      setState(() {
        addressController.text = 'My Location';
      });

      // Capture GPS coordinates in background
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Store GPS coordinates (NO geocoding for customer side)
      setState(() {
        _deliveryLatitude = position.latitude;
        _deliveryLongitude = position.longitude;
      });

      print('✅ Auto-captured GPS: ${position.latitude}, ${position.longitude}');
      print('✅ Customer sees: "My Location" (no geocoding)');
    } catch (e) {
      print('⚠️ Auto GPS capture failed: $e');
      // Still set "My Location" even if GPS fails
      setState(() {
        addressController.text = 'My Location';
      });
    }
  }
  
  Future<void> _loadCatalogData() async {
    try {
      setState(() {
        isLoadingCatalog = true;
      });
      
      // Load catalog data in parallel
      final results = await Future.wait([
        _productService.getGasBrands(),
        _productService.getCylinderSizes(),
        _productService.getProducts(),
      ]);
      
      setState(() {
        brands = results[0] as List<GasBrand>;
        sizes = results[1] as List<CylinderSize>;
        products = results[2] as List<Product>;
        
        // Set default selections
        if (brands.isNotEmpty) selectedBrandId = brands.first.id;
        if (sizes.isNotEmpty) selectedSizeId = sizes.first.id;
        
        isLoadingCatalog = false;
      });
    } catch (e) {
      setState(() {
        isLoadingCatalog = false;
      });
      
      IntelligentErrorHandler.handleError(
        context,
        'Failed to load product catalog: $e',
        errorContext: ErrorContext.ordering,
        onRetry: () => _loadCatalogData(),
      );
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      isLoadingLocation = true;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showErrorSnackBar('Location services are disabled');
        setState(() {
          isLoadingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showErrorSnackBar('Location permissions are denied');
          setState(() {
            isLoadingLocation = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showErrorSnackBar('Location permissions are permanently denied');
        setState(() {
          isLoadingLocation = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        String address = '';
        if (place.street != null && place.street!.isNotEmpty)
          address += place.street!;
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.subLocality!;
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.locality!;
        }

        setState(() {
          addressController.text =
              address.isNotEmpty ? address : 'Current Location';
          _deliveryLatitude = position.latitude;
          _deliveryLongitude = position.longitude;
        });
      }
    } catch (e) {
      _showErrorSnackBar('Failed to get current location');
    } finally {
      setState(() {
        isLoadingLocation = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final appBarHeight = kToolbarHeight + MediaQuery.of(context).padding.top;
    final availableHeight = screenHeight - appBarHeight;

    return Scaffold(
      backgroundColor: const Color(0xFFE8F4FD),
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios,
                color: Color(0xFF1B4B66), size: 18),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
          ),
        ),
        title: Text(
          'Place Fresh Order',
          style: TextStyle(
            color: const Color(0xFF1B4B66),
            fontSize: screenHeight > 700 ? 28 : 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: SizedBox(
              height: availableHeight,
              child: Column(
                children: [
                  // Main content card
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      padding: EdgeInsets.all(screenHeight > 700 ? 20 : 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 1,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Cylinder Brand Section
                          _buildSectionLabel('Cylinder Brand'),
                          SizedBox(height: screenHeight > 700 ? 8 : 6),
                          isLoadingCatalog 
                            ? _buildLoadingDropdown()
                            : _buildPremiumDropdown(
                                value: selectedBrandId,
                                items: brands.map((b) => {'id': b.id, 'name': b.name}).toList(),
                                onChanged: (String? newValue) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    selectedBrandId = newValue!;
                                  });
                                },
                              ),

                          SizedBox(height: screenHeight > 700 ? 16 : 12),

                          // Cylinder Size Section
                          _buildSectionLabel('Cylinder Size'),
                          SizedBox(height: screenHeight > 700 ? 8 : 6),
                          isLoadingCatalog 
                            ? _buildLoadingDropdown()
                            : _buildPremiumDropdown(
                                value: selectedSizeId,
                                items: sizes.map((s) => {'id': s.id, 'name': s.name}).toList(),
                                onChanged: (String? newValue) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    selectedSizeId = newValue!;
                                  });
                                },
                              ),

                          SizedBox(height: screenHeight > 700 ? 16 : 12),

                          // Cylinder Image and Price Section
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Container(
                                      height: screenHeight > 700 ? 100 : 80,
                                      width: screenHeight > 700 ? 100 : 80,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                          width: 1,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.06),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: cylinderImagePath != null
                                          ? ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              child: Image.network(
                                                cylinderImagePath!,
                                                fit: BoxFit.contain,
                                                errorBuilder: (context, error, stackTrace) {
                                                  return Icon(
                                                    Icons.propane_tank_outlined,
                                                    size: screenHeight > 700 ? 50 : 40,
                                                    color: Colors.grey.withOpacity(0.5),
                                                  );
                                                },
                                              ),
                                            )
                                          : Icon(
                                              Icons.propane_tank_outlined,
                                              size:
                                                  screenHeight > 700 ? 50 : 40,
                                              color:
                                                  Colors.grey.withOpacity(0.5),
                                            ),
                                    ),
                                  ),
                                  SizedBox(height: screenHeight > 700 ? 12 : 8),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: screenHeight > 700 ? 16 : 12,
                                      vertical: screenHeight > 700 ? 6 : 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1B4B66)
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      displayPrice,
                                      style: TextStyle(
                                        fontSize: screenHeight > 700 ? 20 : 18,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF1B4B66),
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(height: screenHeight > 700 ? 16 : 12),

                          // Delivery Address Section (READ-ONLY: Auto-populated with "My Location")
                          _buildPremiumTextField(
                            controller: addressController,
                            hintText: 'Delivery Address',
                            prefixIcon: Icons.location_on_outlined,
                            readOnly: true, // Make it read-only since GPS is automatic
                            // NO suffixIcon - GPS captures automatically in background
                          ),

                          SizedBox(height: screenHeight > 700 ? 12 : 8),

                          // Notes Section
                          _buildPremiumTextField(
                            controller: notesController,
                            hintText: 'Notes (optional)',
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Confirm Order Button - Fixed at bottom
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: _buildPremiumButton(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: MediaQuery.of(context).size.height > 700 ? 16 : 14,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF374151),
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _buildPremiumDropdown({
    required String? value,
    required List<Map<String, String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight > 700 ? 52 : 48,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          icon: Container(
            padding: const EdgeInsets.all(2),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 24,
              color: Color(0xFF6B7280),
            ),
          ),
          style: TextStyle(
            fontSize: screenHeight > 700 ? 17 : 16,
            color: const Color(0xFF1B4B66),
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(12),
          onChanged: onChanged,
          items: items.map<DropdownMenuItem<String>>((Map<String, String> item) {
            return DropdownMenuItem<String>(
              value: item['id'],
              child: Text(item['name']!),
            );
          }).toList(),
        ),
      ),
    );
  }
  
  Widget _buildLoadingDropdown() {
    final screenHeight = MediaQuery.of(context).size.height;
    
    return Container(
      height: screenHeight > 700 ? 52 : 48,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1B4B66)),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumTextField({
    required TextEditingController controller,
    required String hintText,
    IconData? prefixIcon,
    Widget? suffixIcon,
    int maxLines = 1,
    bool readOnly = false,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight > 700 ? 52 : 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        readOnly: readOnly,
        style: TextStyle(
          fontSize: screenHeight > 700 ? 16 : 15,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF1F2937),
          letterSpacing: -0.2,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: const Color(0xFF9CA3AF),
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            fontSize: screenHeight > 700 ? 16 : 15,
          ),
          prefixIcon: prefixIcon != null
              ? Icon(
                  prefixIcon,
                  color: const Color(0xFF6B7280),
                  size: 20,
                )
              : null,
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: screenHeight > 700 ? 16 : 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: Color(0xFFE2E8F0),
              width: 1,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: Color(0xFFE2E8F0),
              width: 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: Color(0xFF1B4B66),
              width: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumButton() {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      width: double.infinity,
      height: screenHeight > 700 ? 56 : 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF22C55E).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: isLoadingCatalog || isPlacingOrder ? null : () {
          HapticFeedback.mediumImpact();
          _confirmOrder();
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF22C55E),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        child: isPlacingOrder 
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(
              isLoadingCatalog ? 'Loading...' : 'Confirm Order',
              style: TextStyle(
                fontSize: screenHeight > 700 ? 18 : 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
      ),
    );
  }

  Future<void> _confirmOrder() async {
    if (addressController.text.isEmpty) {
      _showErrorSnackBar('Please enter a delivery address');
      return;
    }
    
    if (selectedProduct == null) {
      _showErrorSnackBar('Please select a product');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        final product = selectedProduct!;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Order Confirmation',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF1B4B66),
              letterSpacing: -0.3,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildConfirmationRow('Brand', product.brandName),
              _buildConfirmationRow('Size', product.sizeName),
              _buildConfirmationRow('Price', 'KES ${product.basePrice.toStringAsFixed(0)}'),
              _buildConfirmationRow('Delivery Fee', 'KES ${product.deliveryFee.toStringAsFixed(0)}'),
              _buildConfirmationRow('Total', 'KES ${product.totalPrice.toStringAsFixed(0)}'),
              _buildConfirmationRow('Address', addressController.text),
              if (notesController.text.isNotEmpty)
                _buildConfirmationRow('Notes', notesController.text),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop(false);
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF6B7280),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Confirm',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    ) ?? false;
    
    if (!confirmed) return;
    
    await _placeRealOrder();
  }
  
  Future<void> _placeRealOrder() async {
    setState(() {
      isPlacingOrder = true;
    });

    try {
      final product = selectedProduct!;

      // Get or create address with actual GPS coordinates
      final addressService = AddressService();
      final addressId = await addressService.getOrCreateDefaultAddress(
        fullAddress: addressController.text,
        latitude: _deliveryLatitude,
        longitude: _deliveryLongitude,
      );

      // Create real order via API using new format
      final orderResponse = await _orderService.createOrder(
        productId: product.id,
        customerAddressId: addressId,
        quantity: 1,
        paymentMethod: 'CASH',
        deliveryNotes: notesController.text.trim().isNotEmpty
          ? notesController.text.trim()
          : null,
        urgencyLevel: 'normal',
      );

      setState(() {
        isPlacingOrder = false;
      });

      if (orderResponse.success) {
        SnackBarHelper.showCustom(
          context,
          '🎉 Order placed successfully!',
          backgroundColor: AppColors.universalSuccess,
          icon: Icons.check_circle,
          duration: const Duration(seconds: 3),
        );

        // Navigate to order status screen to show order progression until driver accepts
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OrderStatusScreen(
              orderData: {
                'id': orderResponse.order?.id ?? 'order_${DateTime.now().millisecondsSinceEpoch}',
                'customer_id': orderResponse.order?.customerId,
                'vendor_id': orderResponse.order?.vendorId,
                'gasType': product.name,
                'gasWeight': 'Standard Size',
                'price': product.basePrice,
                'deliveryFee': product.deliveryFee,
                'location': addressController.text.isNotEmpty ? addressController.text : 'Current Location',
                'delivery_latitude': _deliveryLatitude,
                'delivery_longitude': _deliveryLongitude,
                'date': DateTime.now(),
                'status': 'Confirmed',
                'notes': notesController.text.trim().isNotEmpty ? notesController.text.trim() : null,
              },
            ),
          ),
        );
      } else {
        IntelligentErrorHandler.handleError(
          context,
          orderResponse.message ?? 'Failed to place order',
          errorContext: ErrorContext.orderCreation,
          onRetry: () => _placeRealOrder(),
        );
      }
    } catch (e) {
      setState(() {
        isPlacingOrder = false;
      });

      IntelligentErrorHandler.handleError(
        context,
        'Failed to place order: $e',
        errorContext: ErrorContext.orderCreation,
        onRetry: () => _placeRealOrder(),
      );
    }
  }

  Widget _buildConfirmationRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    addressController.dispose();
    notesController.dispose();
    super.dispose();
  }
}