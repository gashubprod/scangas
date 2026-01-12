import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:math';
// TODO: Replace with Mapbox implementation
// import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'payment_screen.dart'; // Assuming this file exists for navigation
import 'dart:ui';

// ENTERPRISE UBER-LIKE IMPORTS
import '../core/services/order_tracking_service.dart';

// Temporary placeholder types until Mapbox is fully integrated
class LatLng {
  final double latitude;
  final double longitude;
  LatLng(this.latitude, this.longitude);
}

class MarkerId {
  final String value;
  const MarkerId(this.value);
}

class InfoWindow {
  final String title;
  const InfoWindow({required this.title});
}

class Marker {
  final MarkerId markerId;
  final LatLng position;
  final dynamic icon;
  final InfoWindow infoWindow;
  Marker({required this.markerId, required this.position, this.icon, this.infoWindow = const InfoWindow(title: '')});
}

class BitmapDescriptor {
  static BitmapDescriptor defaultMarkerWithHue(double hue) => BitmapDescriptor();
  static double get hueGreen => 120.0;
  static BitmapDescriptor fromBytes(dynamic bytes) => BitmapDescriptor();
}

class CameraPosition {
  final LatLng target;
  final double zoom;
  CameraPosition({required this.target, this.zoom = 14.0});
}

class CameraUpdate {
  static CameraUpdate newLatLng(LatLng latLng) => CameraUpdate();
}

class GoogleMapController {
  Future<void> animateCamera(CameraUpdate cameraUpdate) async {}
}

class GoogleMap extends StatelessWidget {
  final CameraPosition initialCameraPosition;
  final Set<Marker>? markers;
  final Function(GoogleMapController)? onMapCreated;
  final bool? myLocationEnabled;
  final bool? myLocationButtonEnabled;

  const GoogleMap({
    super.key,
    required this.initialCameraPosition,
    this.markers,
    this.onMapCreated,
    this.myLocationEnabled,
    this.myLocationButtonEnabled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[300],
      child: const Center(
        child: Text('Map will be displayed here\n(Mapbox integration pending)', textAlign: TextAlign.center),
      ),
    );
  }
}

class DriverTrackingScreen extends StatefulWidget {
  final Map<String, dynamic>? orderData;

  const DriverTrackingScreen({
    super.key,
    this.orderData,
  });

  @override
  State<DriverTrackingScreen> createState() => _DriverTrackingScreenState();
}

class _DriverTrackingScreenState extends State<DriverTrackingScreen>
    with TickerProviderStateMixin {
  bool _showMap = false;
  late AnimationController _slideController;
  late AnimationController _fadeController;
  late AnimationController _mapTransitionController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _mapOpacityAnimation;

  Timer? _transitionTimer;
  Timer? _deliveryTimer;
  int _deliveryMinutes = 4;

  String _driverName = "Clifford"; // Default driver name
  double _driverDistance = 1.0;
  String _customerAddress = "Getting location...";
  String _driverAddress = "19 Mogotio Rd, Nairobi";

  // Driver position (about 1km from customer)
  double _driverLatitude = -1.2921;
  double _driverLongitude = 36.8219;

  // Customer position (default Nairobi coordinates)
  double _customerLatitude = -1.2841;
  double _customerLongitude = 36.8155;

  late GoogleMapController _mapController;

  bool _locationLoaded = false;

  BitmapDescriptor? _bikeMarkerIcon;

  // ENTERPRISE UBER-LIKE REAL-TIME TRACKING
  late OrderTrackingService _trackingService;
  StreamSubscription<OrderStatusUpdate>? _orderStatusSubscription;
  StreamSubscription<DriverUpdate>? _driverUpdateSubscription;
  StreamSubscription<String>? _connectionSubscription;

  String _orderStatus = 'confirmed';
  String _statusMessage = 'Looking for a driver near you...';
  bool _driverFound = false;
  String? _currentOrderId;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _initializeRealTimeTracking(); // ENTERPRISE UBER-LIKE TRACKING
    _initializeTracking();
    _loadBikeEmojiMarker();
  }

  /// Initialize ENTERPRISE UBER-LIKE real-time tracking
  void _initializeRealTimeTracking() {
    _trackingService = OrderTrackingService.instance;

    // Extract order ID from order data
    _currentOrderId = widget.orderData?['id']?.toString();

    if (_currentOrderId != null) {
      print('🎯 UBER-LIKE TRACKING: Starting real-time tracking for order: $_currentOrderId');

      // Start WebSocket connection for this order
      _trackingService.startTracking(_currentOrderId!);

      // Listen for order status updates with auto-transition logic
      _orderStatusSubscription = _trackingService.orderStatusUpdates.listen((update) {
        print('📱 RECEIVED ORDER UPDATE: ${update.status} - ${update.message}');

        if (mounted) {
          setState(() {
            _orderStatus = update.status;
            _statusMessage = update.message;

            // Handle auto-transition triggers
            if (update.metadata != null && update.metadata!['auto_transition'] == true) {
              print('🔄 AUTO-TRANSITION TRIGGERED: ${update.metadata!['transition_to']}');
              _handleAutoTransition(update);
            }
          });

          // Update driver info when available
          if (update.driverInfo != null) {
            _updateDriverInfo(update.driverInfo!);
          }
        }
      });

      // Listen for driver updates
      _driverUpdateSubscription = _trackingService.driverUpdates.listen((driverUpdate) {
        print('🚗 DRIVER UPDATE: ${driverUpdate.driverName}');
        if (mounted) {
          _updateDriverInfo(driverUpdate);
        }
      });

      // Listen for connection status
      _connectionSubscription = _trackingService.connectionStatus.listen((status) {
        print('🔗 WebSocket Status: $status');
        if (mounted && status == 'connected') {
          setState(() {
            _statusMessage = 'Connected - Looking for drivers...';
          });
        }
      });
    } else {
      print('⚠️ No order ID found, using simulated tracking');
    }
  }

  /// Handle auto-transition logic for UBER-LIKE experience
  void _handleAutoTransition(OrderStatusUpdate update) {
    final transitionTo = update.metadata?['transition_to'];

    switch (transitionTo) {
      case 'tracking_screen':
        // Already on tracking screen, just update state
        setState(() {
          _driverFound = true;
          _orderStatus = 'driver_assigned';
          _statusMessage = '🎉 Driver found! ${update.message}';
        });

        // Show celebration animation
        HapticFeedback.heavyImpact();
        _showDriverFoundCelebration();
        break;

      default:
        print('🔄 Unknown transition: $transitionTo');
    }
  }

  /// Update driver information from real-time updates
  void _updateDriverInfo(DriverUpdate driverUpdate) {
    setState(() {
      _driverName = driverUpdate.driverName;
      _driverFound = true;

      // Update driver location if available
      if (driverUpdate.latitude != null && driverUpdate.longitude != null) {
        _driverLatitude = driverUpdate.latitude!;
        _driverLongitude = driverUpdate.longitude!;
        _calculateDistance();
      }

      // Update ETA if available
      if (driverUpdate.estimatedArrival != null) {
        _deliveryMinutes = driverUpdate.estimatedArrival!.round();
      }
    });
  }

  /// Calculate distance between driver and customer
  void _calculateDistance() {
    final distance = Geolocator.distanceBetween(
      _driverLatitude,
      _driverLongitude,
      _customerLatitude,
      _customerLongitude,
    );

    setState(() {
      _driverDistance = distance / 1000; // Convert to kilometers
    });
  }

  /// Show celebration when driver is found
  void _showDriverFoundCelebration() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.celebration, color: Colors.white),
            const SizedBox(width: 8),
            Text('🎉 Driver ${_driverName} is on the way!'),
          ],
        ),
        backgroundColor: const Color(0xFF00AE04),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _loadBikeEmojiMarker() async {
    final BitmapDescriptor emojiMarker = await _createBikeEmojiMarker();
    setState(() {
      _bikeMarkerIcon = emojiMarker;
    });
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
    _mapTransitionController = AnimationController(
      duration: const Duration(milliseconds: 1000),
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

    _mapOpacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _mapTransitionController,
      curve: Curves.easeInOut,
    ));

    // Start initial animations
    _slideController.forward();
    _fadeController.forward();

    // The transition to map will now be triggered only after location is loaded
    // and after the initial 2-second delay.
  }

  void _initializeTracking() {
    _getCurrentLocation().then((_) {
      // Only start the map transition timer after location is loaded
      _transitionTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          _transitionToMap();
        }
      });
    });
    _startDeliveryCountdown();
  }

  void _transitionToMap() {
    setState(() {
      _showMap = true;
    });
    _mapTransitionController.forward();
    // Start the 10-second timer for payment screen AFTER map transition
    Future.delayed(const Duration(seconds: 10), () {
      if (mounted) {
        _goToPaymentScreen();
      }
    });
  }

  void _calculateDriverPosition() {
    // Calculate driver position approximately 1km away from customer
    const double earthRadius = 6371000; // meters
    const double distance = 1000; // 1km in meters

    final random = Random();
    double bearing = random.nextDouble() * 2 * pi;

    double lat1Rad = _customerLatitude * (pi / 180);
    double lon1Rad = _customerLongitude * (pi / 180);
    double angularDistance = distance / earthRadius;

    double lat2Rad = asin(sin(lat1Rad) * cos(angularDistance) +
        cos(lat1Rad) * sin(angularDistance) * cos(bearing));

    double lon2Rad = lon1Rad +
        atan2(sin(bearing) * sin(angularDistance) * cos(lat1Rad),
            cos(angularDistance) - sin(lat1Rad) * sin(lat2Rad));

    setState(() {
      _driverLatitude = lat2Rad * (180 / pi);
      _driverLongitude = lon2Rad * (180 / pi);
      _driverDistance = 1.0;
    });

    _getDriverAddress();
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _customerAddress = "Savanna, Nairobi, Kenya";
          _locationLoaded = true; // Set to true even if location not enabled
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _customerAddress = "Savanna, Nairobi, Kenya";
            _locationLoaded = true; // Set to true even if permission denied
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _customerAddress = "Savanna, Nairobi, Kenya";
          _locationLoaded =
              true; // Set to true even if permission denied forever
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      setState(() {
        _customerLatitude = position.latitude;
        _customerLongitude = position.longitude;
        _locationLoaded = true;
      });

      await _convertCoordinatesToAddress(position);
      _calculateDriverPosition();
    } catch (e) {
      debugPrint('Error getting current location: $e');
      setState(() {
        _customerAddress = "Savanna, Nairobi, Kenya";
        _locationLoaded =
            true; // Ensure _locationLoaded is true on error as well
      });
    }
  }

  Future<void> _convertCoordinatesToAddress(Position position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty && mounted) {
        Placemark place = placemarks[0];
        String address = '';

        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          address += '${place.subLocality}, ';
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          address += '${place.locality}, ';
        }
        if (place.country != null && place.country!.isNotEmpty) {
          address += place.country!;
        }

        address = address.replaceAll(RegExp(r', $'), '');

        setState(() {
          _customerAddress = address.isNotEmpty ? address : 'Current Location';
        });
      }
    } catch (e) {
      debugPrint('Error converting coordinates to address: $e');
    }
  }

  Future<void> _getDriverAddress() async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        _driverLatitude,
        _driverLongitude,
      );

      if (placemarks.isNotEmpty && mounted) {
        Placemark place = placemarks[0];
        String address = '';

        if (place.street != null && place.street!.isNotEmpty) {
          address += '${place.street}, ';
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          address += place.locality!;
        }

        address = address.replaceAll(RegExp(r', $'), '');

        setState(() {
          _driverAddress =
              address.isNotEmpty ? address : '19 Mogotio Rd, Nairobi';
        });
      }
    } catch (e) {
      debugPrint('Error getting driver address: $e');
    }
  }

  void _startDeliveryCountdown() {
    _deliveryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_deliveryMinutes > 1) {
            _deliveryMinutes--;
            // Simulate driver getting closer
            if (_driverDistance > 0.1) {
              _driverDistance = (_driverDistance - 0.2).clamp(0.0, 10.0);
            }
          } else {
            _deliveryMinutes = 1;
            timer.cancel();
          }
        });
      }
    });
    // The 10-second delay for payment screen is now handled in _transitionToMap
  }

  // Replace with the actual driver phone number
  final String driverPhoneNumber = '+254712345678';

  void _makeCall() async {
    final Uri url = Uri(scheme: 'tel', path: driverPhoneNumber);
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      // Using a SnackBar for user feedback instead of alert()
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch phone dialer')),
      );
    }
  }

  void _goBack() {
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  // Helper function to safely convert dynamic values to double
  double _safeToDouble(dynamic value, double defaultValue) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      try {
        return double.parse(value);
      } catch (e) {
        return defaultValue;
      }
    }
    return defaultValue;
  }

  void _goToPaymentScreen() {
    if (widget.orderData != null) {
      // Add default delivery fee if not present
      final Map<String, dynamic> orderData = Map.from(widget.orderData!);
      if (!orderData.containsKey('deliveryFee')) {
        orderData['deliveryFee'] = 200.0; // Default delivery fee
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ConfirmPaymentScreen(
            cylinderImage:
                orderData['image'] ?? 'assets/images/gas_cylinder.png',
            cylinderSize: orderData['weight'] ?? '6kg',
            price: _safeToDouble(orderData['price'], 1500.0),
            deliveryFee: _safeToDouble(orderData['deliveryFee'], 200.0),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    // ENTERPRISE UBER-LIKE CLEANUP
    _orderStatusSubscription?.cancel();
    _driverUpdateSubscription?.cancel();
    _connectionSubscription?.cancel();
    _trackingService.stopTracking();

    // Original cleanup
    _slideController.dispose();
    _fadeController.dispose();
    _mapTransitionController.dispose();
    _transitionTimer?.cancel();
    _deliveryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDF4EC),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Calculate dynamic sizes based on screen constraints
            final screenHeight = constraints.maxHeight;
            final screenWidth = constraints.maxWidth;

            return Stack(
              children: [
                // Track Order Screen (shows first)
                if (!_showMap)
                  SlideTransition(
                    position: _slideAnimation,
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      // Pass constraints to the build method
                      child: _buildTrackOrderScreen(screenHeight, screenWidth),
                    ),
                  ),

                // Live Map Screen (shows after transition and location loaded)
                if (_showMap)
                  FadeTransition(
                    opacity: _mapOpacityAnimation,
                    // Pass constraints to the build method
                    child: _buildLiveMapScreen(screenHeight, screenWidth),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTrackOrderScreen(double screenHeight, double screenWidth) {
    return Column(
      children: [
        // Custom App Bar
        Container(
          height: screenHeight * 0.08, // Responsive height
          padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.05), // Responsive padding
          child: Row(
            children: [
              Container(
                width: screenHeight * 0.05, // Responsive size
                height: screenHeight * 0.05, // Responsive size
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(
                      screenHeight * 0.025), // Responsive border radius
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: screenHeight * 0.018, // Responsive blur
                      offset:
                          Offset(0, screenHeight * 0.006), // Responsive offset
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(screenHeight * 0.025),
                    onTap: _goBack,
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      color: const Color(0xFF333333),
                      size: screenHeight * 0.022, // Responsive icon size
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    'Track Order',
                    style: TextStyle(
                      fontSize: screenHeight * 0.025, // Responsive font size
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                ),
              ),
              Container(
                width: screenHeight * 0.05,
                height: screenHeight * 0.05,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(screenHeight * 0.025),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: screenHeight * 0.018,
                      offset: Offset(0, screenHeight * 0.006),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.content_copy,
                  color: const Color(0xFF333333),
                  size: screenHeight * 0.022,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.spaceEvenly, // Distribute space evenly
            children: [
              // Driver Animation Circle
              Container(
                width: screenHeight * 0.12,
                height: screenHeight * 0.12,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: screenHeight * 0.035,
                      offset: Offset(0, screenHeight * 0.018),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: screenHeight * 0.06,
                    height: screenHeight * 0.06,
                    decoration: BoxDecoration(
                      color: const Color(0xFF00AE04).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.motorcycle,
                      size: screenHeight * 0.035,
                      color: const Color(0xFF00AE04),
                    ),
                  ),
                ),
              ),

              // "You" indicator
              Column(
                children: [
                  Container(
                    width: screenHeight * 0.015,
                    height: screenHeight * 0.015,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00AE04),
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.01),
                  Text(
                    'You',
                    style: TextStyle(
                      fontSize: screenHeight * 0.02,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF333333),
                    ),
                  ),
                ],
              ),

              // Arrival Time
              Text(
                'Arriving in $_deliveryMinutes min',
                style: TextStyle(
                  fontSize: screenHeight * 0.032,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF333333),
                ),
              ),

              // Driver Info Card
              Container(
                margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                padding: EdgeInsets.all(screenHeight * 0.018),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(screenHeight * 0.02),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: screenHeight * 0.025,
                      offset: Offset(0, screenHeight * 0.012),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: screenHeight * 0.05,
                      height: screenHeight * 0.05,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00AE04).withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(screenHeight * 0.025),
                      ),
                      child: Icon(
                        Icons.person,
                        color: const Color(0xFF00AE04),
                        size: screenHeight * 0.025,
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _driverName,
                            style: TextStyle(
                              fontSize: screenHeight * 0.02,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF333333),
                            ),
                          ),
                          Text(
                            'Driver • ${_driverDistance.toStringAsFixed(1)} km away',
                            style: TextStyle(
                              fontSize: screenHeight * 0.016,
                              color: const Color(0xFF666666),
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _makeCall,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                            vertical: screenHeight * 0.01),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00AE04),
                          borderRadius:
                              BorderRadius.circular(screenHeight * 0.025),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00AE04).withOpacity(0.18),
                              blurRadius: screenHeight * 0.01,
                              offset: Offset(0, screenHeight * 0.0025),
                            ),
                          ],
                        ),
                        child: Text(
                          'Call',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: screenHeight * 0.018,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Location Info Card
              Container(
                margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                padding: EdgeInsets.all(screenHeight * 0.018),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(screenHeight * 0.02),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: screenHeight * 0.025,
                      offset: Offset(0, screenHeight * 0.012),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: const Color(0xFF00AE04),
                          size: screenHeight * 0.025,
                        ),
                        SizedBox(width: screenWidth * 0.03),
                        Expanded(
                          child: Text(
                            'Your address: $_customerAddress',
                            style: TextStyle(
                              fontSize: screenHeight * 0.016,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF333333),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.015),
                    Row(
                      children: [
                        Icon(
                          Icons.home_work,
                          color: const Color(0xFF00AE04),
                          size: screenHeight * 0.025,
                        ),
                        SizedBox(width: screenWidth * 0.03),
                        Expanded(
                          child: Text(
                            'Driver address: $_driverAddress',
                            style: TextStyle(
                              fontSize: screenHeight * 0.016,
                              color: const Color(0xFF666666),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveMapScreen(double screenHeight, double screenWidth) {
    if (!_locationLoaded) {
      // If location is not loaded, display the track order screen content
      // instead of a loading indicator. This ensures a seamless transition.
      return _buildTrackOrderScreen(screenHeight, screenWidth);
    }

    return Column(
      children: [
        // Custom App Bar
        Container(
          height: screenHeight * 0.08,
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          child: Row(
            children: [
              Container(
                width: screenHeight * 0.05,
                height: screenHeight * 0.05,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(screenHeight * 0.025),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: screenHeight * 0.018,
                      offset: Offset(0, screenHeight * 0.006),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(screenHeight * 0.025),
                    onTap: _goBack,
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      color: const Color(0xFF333333),
                      size: screenHeight * 0.022,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    'Live Map',
                    style: TextStyle(
                      fontSize: screenHeight * 0.025,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                ),
              ),
              Container(
                width: screenHeight * 0.05,
                height: screenHeight * 0.05,
                decoration: BoxDecoration(
                  color: const Color(0xFF00AE04),
                  borderRadius: BorderRadius.circular(screenHeight * 0.025),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00AE04).withOpacity(0.3),
                      blurRadius: screenHeight * 0.018,
                      offset: Offset(0, screenHeight * 0.006),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.visibility,
                  color: Colors.white,
                  size: screenHeight * 0.022,
                ),
              ),
            ],
          ),
        ),

        // Map Container
        Expanded(
          flex: 3, // Give more space to the map
          child: Container(
            margin: EdgeInsets.all(screenWidth * 0.05),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(screenHeight * 0.025),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: screenHeight * 0.025,
                  offset: Offset(0, screenHeight * 0.012),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(screenHeight * 0.025),
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: LatLng(_customerLatitude, _customerLongitude),
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('customer'),
                    position: LatLng(_customerLatitude, _customerLongitude),
                    infoWindow: const InfoWindow(title: 'You'),
                  ),
                  Marker(
                    markerId: const MarkerId('driver'),
                    position: LatLng(_driverLatitude, _driverLongitude),
                    infoWindow: const InfoWindow(title: 'Driver'),
                    icon: _bikeMarkerIcon ??
                        BitmapDescriptor.defaultMarkerWithHue(
                            BitmapDescriptor.hueGreen),
                  ),
                },
                onMapCreated: (controller) {
                  _mapController = controller;
                  _mapController.animateCamera(
                    CameraUpdate.newLatLng(
                      LatLng(_customerLatitude, _customerLongitude),
                    ),
                  );
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: true,
              ),
            ),
          ),
        ),

        // Bottom Info Section
        Expanded(
          flex: 2, // Give less space to the info section
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Arrival Time
                Text(
                  'Arriving in $_deliveryMinutes min',
                  style: TextStyle(
                    fontSize: screenHeight * 0.032,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF333333),
                  ),
                ),

                // Driver Info Card
                Container(
                  padding: EdgeInsets.all(screenHeight * 0.018),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(screenHeight * 0.02),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: screenHeight * 0.025,
                        offset: Offset(0, screenHeight * 0.012),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: screenHeight * 0.05,
                        height: screenHeight * 0.05,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00AE04).withOpacity(0.1),
                          borderRadius:
                              BorderRadius.circular(screenHeight * 0.025),
                        ),
                        child: Icon(
                          Icons.person,
                          color: const Color(0xFF00AE04),
                          size: screenHeight * 0.025,
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.04),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _driverName,
                              style: TextStyle(
                                fontSize: screenHeight * 0.02,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            Text(
                              'Driver • ${_driverDistance.toStringAsFixed(1)} km away',
                              style: TextStyle(
                                fontSize: screenHeight * 0.016,
                                color: const Color(0xFF666666),
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _makeCall,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.04,
                              vertical: screenHeight * 0.01),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00AE04),
                            borderRadius:
                                BorderRadius.circular(screenHeight * 0.025),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF00AE04).withOpacity(0.18),
                                blurRadius: screenHeight * 0.01,
                                offset: Offset(0, screenHeight * 0.0025),
                              ),
                            ],
                          ),
                          child: Text(
                            'Call',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: screenHeight * 0.018,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Address Information
                Container(
                  padding: EdgeInsets.all(screenHeight * 0.018),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(screenHeight * 0.02),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: screenHeight * 0.025,
                        offset: Offset(0, screenHeight * 0.012),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            color: const Color(0xFF00AE04),
                            size: screenHeight * 0.025,
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          Expanded(
                            child: Text(
                              'Your address: $_customerAddress',
                              style: TextStyle(
                                fontSize: screenHeight * 0.016,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF333333),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: screenHeight * 0.015),
                      Row(
                        children: [
                          Icon(
                            Icons.home_work,
                            color: const Color(0xFF00AE04),
                            size: screenHeight * 0.025,
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          Expanded(
                            child: Text(
                              'Driver address: $_driverAddress',
                              style: TextStyle(
                                fontSize: screenHeight * 0.016,
                                color: const Color(0xFF666666),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Custom painter to draw map-like roads and areas (kept from original for visual effect)
class MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    // Draw roads
    paint.color = const Color(0xFFBDBDBD);
    paint.strokeWidth = 3;
    paint.style = PaintingStyle.stroke;

    // Main roads
    final path = Path();
    path.moveTo(0, size.height * 0.3);
    path.quadraticBezierTo(size.width * 0.3, size.height * 0.4,
        size.width * 0.6, size.height * 0.2);
    path.quadraticBezierTo(
        size.width * 0.8, size.height * 0.1, size.width, size.height * 0.4);
    canvas.drawPath(path, paint);

    // Secondary road
    final path2 = Path();
    path2.moveTo(size.width * 0.2, size.height * 0.8);
    path2.quadraticBezierTo(size.width * 0.5, size.height * 0.7,
        size.width * 0.8, size.height * 0.9);
    canvas.drawPath(path2, paint);

    // Draw some "blocks"
    paint.style = PaintingStyle.fill;
    paint.color = const Color(0xFFE0E0E0);
    canvas.drawRect(
        Rect.fromLTWH(size.width * 0.1, size.height * 0.1, 40, 40), paint);
    canvas.drawRect(
        Rect.fromLTWH(size.width * 0.7, size.height * 0.3, 30, 30), paint);
    canvas.drawRect(
        Rect.fromLTWH(size.width * 0.5, size.height * 0.7, 35, 35), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Helper function to create a bike emoji marker for Google Maps
Future<BitmapDescriptor> _createBikeEmojiMarker() async {
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final TextPainter textPainter = TextPainter(
    text: const TextSpan(
      text: '🚲', // Bike emoji
      style: TextStyle(fontSize: 32),
    ),
    textDirection: TextDirection.ltr,
  );
  textPainter.layout();
  textPainter.paint(canvas, Offset.zero);
  final img = await recorder.endRecording().toImage(
        textPainter.width.toInt(),
        textPainter.height.toInt(),
      );
  final data = await img.toByteData(format: ImageByteFormat.png);
  return BitmapDescriptor.fromBytes(data!.buffer.asUint8List());
}
