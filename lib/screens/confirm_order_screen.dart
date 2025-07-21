import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';

class ConfirmOrderScreen extends StatefulWidget {
  const ConfirmOrderScreen({super.key});

  @override
  State<ConfirmOrderScreen> createState() => _ConfirmOrderScreenState();
}

class _ConfirmOrderScreenState extends State<ConfirmOrderScreen> {
  String? _location;
  Map<String, dynamic>? _qrData;
  String? _rawQrCode;
  final TextEditingController _notesController = TextEditingController();
  bool _isLoadingLocation = true;

  // Default gas cylinder info (fallback)
  Map<String, dynamic> _defaultGasInfo = {
    'size': '13kg',
    'brand': 'Total Kenya',
    'type': 'LPG Cylinder',
    'price': 'KSh 2,500'
  };

  @override
  void initState() {
    super.initState();
    _fetchLocation();
  }

  Future<void> _fetchLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _location = "Location services disabled";
          _isLoadingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _location = "Location permissions denied";
            _isLoadingLocation = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _location = "Location permissions permanently denied";
          _isLoadingLocation = false;
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      setState(() {
        _location = "Lat: ${pos.latitude.toStringAsFixed(5)}, Lng: ${pos.longitude.toStringAsFixed(5)}";
        _isLoadingLocation = false;
      });
    } catch (e) {
      setState(() {
        _location = "Failed to get location: ${e.toString()}";
        _isLoadingLocation = false;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Get the arguments passed from scan screen
    final arguments = ModalRoute.of(context)?.settings.arguments;
    
    if (arguments != null) {
      if (arguments is Map<String, dynamic>) {
        // If arguments is a map (as passed from scan screen)
        _rawQrCode = arguments['qrCode'] as String?;
      } else if (arguments is String) {
        // If arguments is just a string
        _rawQrCode = arguments;
      }
      
      // Parse QR code data
      _parseQrData(_rawQrCode);
    }
  }

  void _parseQrData(String? qrCode) {
    if (qrCode == null || qrCode.isEmpty) {
      _qrData = _defaultGasInfo;
      return;
    }

    try {
      // Try to parse as JSON first
      final decoded = jsonDecode(qrCode);
      if (decoded is Map<String, dynamic>) {
        _qrData = decoded;
        return;
      }
    } catch (e) {
      // Not JSON, try other parsing methods
    }

    try {
      // Try to parse as key-value pairs (e.g., "size=13kg,brand=Total,price=2500")
      if (qrCode.contains('=')) {
        Map<String, dynamic> parsedData = {};
        final pairs = qrCode.split(',');
        
        for (String pair in pairs) {
          final keyValue = pair.split('=');
          if (keyValue.length == 2) {
            parsedData[keyValue[0].trim()] = keyValue[1].trim();
          }
        }
        
        if (parsedData.isNotEmpty) {
          // Merge with default data
          _qrData = {..._defaultGasInfo, ...parsedData};
          return;
        }
      }
    } catch (e) {
      debugPrint('Error parsing QR as key-value pairs: $e');
    }

    // If all parsing fails, use the raw QR code with default info
    _qrData = {
      ..._defaultGasInfo,
      'qrCode': qrCode,
      'scannedAt': DateTime.now().toIso8601String(),
    };
  }

  void _confirmOrder() {
    if (_location == null || _location!.contains('denied') || _location!.contains('disabled')) {
      _showLocationErrorDialog();
      return;
    }

    final notes = _notesController.text.trim();
    
    final orderData = {
      'qrData': _qrData,
      'rawQrCode': _rawQrCode,
      'location': _location,
      'notes': notes,
      'timestamp': DateTime.now().toIso8601String(),
    };

    debugPrint("Order Confirmed: ${jsonEncode(orderData)}");

    // Navigate to tracking screen with order data
    Navigator.pushNamed(
      context, 
      '/track',
      arguments: orderData,
    );
  }

  void _showLocationErrorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Location Required'),
        content: const Text(
          'We need your location to deliver the gas cylinder. Please enable location services and grant permission.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _fetchLocation();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF7B2F),
        elevation: 0,
        title: Text(
          "Confirm Order",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gassy mascot header
            Center(
              child: Column(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF7B2F).withOpacity(0.3),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/gassy.png',
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF7B2F).withOpacity(0.3),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.propane_tank,
                            color: Colors.white,
                            size: 60,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "Almost there! 🎉",
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2D3436),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Please review your order details",
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: const Color(0xFF636E72),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Gas Cylinder Info Card
            _buildSectionCard(
              title: "Gas Cylinder Details",
              icon: Icons.propane_tank_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow("QR Code", _rawQrCode ?? "N/A"),
                  const SizedBox(height: 12),
                  _buildInfoRow("Size", _qrData?['size'] ?? _defaultGasInfo['size']),
                  const SizedBox(height: 12),
                  _buildInfoRow("Brand", _qrData?['brand'] ?? _defaultGasInfo['brand']),
                  const SizedBox(height: 12),
                  _buildInfoRow("Type", _qrData?['type'] ?? _defaultGasInfo['type']),
                  if (_qrData?['price'] != null) ...[
                    const SizedBox(height: 12),
                    _buildInfoRow("Price", _qrData!['price']),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Delivery Location Card
            _buildSectionCard(
              title: "Delivery Location",
              icon: Icons.location_on_rounded,
              child: _isLoadingLocation
                  ? const Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text("Getting your location..."),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _location != null && 
                              !_location!.contains('denied') && 
                              !_location!.contains('disabled')
                                  ? Icons.check_circle
                                  : Icons.error,
                              color: _location != null && 
                                     !_location!.contains('denied') && 
                                     !_location!.contains('disabled')
                                  ? Colors.green
                                  : Colors.red,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _location ?? "Unable to get location",
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                        if (_location != null && 
                            (_location!.contains('denied') || _location!.contains('disabled')))
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: TextButton.icon(
                              onPressed: _fetchLocation,
                              icon: const Icon(Icons.refresh),
                              label: const Text("Retry"),
                            ),
                          ),
                      ],
                    ),
            ),

            const SizedBox(height: 24),

            // Additional Notes Card
            _buildSectionCard(
              title: "Additional Notes (Optional)",
              icon: Icons.note_alt_rounded,
              child: TextField(
                controller: _notesController,
                decoration: InputDecoration(
                  hintText: "Any special delivery instructions...",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFFF7B2F), width: 2),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
                maxLines: 3,
                maxLength: 200,
              ),
            ),

            const SizedBox(height: 32),

            // Confirm Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _confirmOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF7B2F),
                  foregroundColor: Colors.white,
                  elevation: 4,
                  shadowColor: const Color(0xFFFF7B2F).withOpacity(0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      "CONFIRM ORDER",
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF7B2F).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFFFF7B2F),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2D3436),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            "$label:",
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w500,
              color: const Color(0xFF636E72),
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2D3436),
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}