import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:math';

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

  String _driverName = "James";
  double _driverDistance = 1.0;
  String _customerAddress = "Getting location...";
  String _driverAddress = "19 Mogotio Rd, Nairobi";

  // Driver position (about 1km from customer)
  double _driverLatitude = -1.2921;
  double _driverLongitude = 36.8219;

  // Customer position (default Nairobi coordinates)
  double _customerLatitude = -1.2841;
  double _customerLongitude = 36.8155;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _initializeTracking();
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

    // Auto-transition to map after 2 seconds
    _transitionTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        _transitionToMap();
      }
    });
  }

  void _initializeTracking() {
    _getCurrentLocation();
    _startDeliveryCountdown();
    _calculateDriverPosition();
  }

  void _transitionToMap() {
    setState(() {
      _showMap = true;
    });
    _mapTransitionController.forward();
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
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _customerAddress = "Savanna, Nairobi, Kenya";
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _customerAddress = "Savanna, Nairobi, Kenya";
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
      });

      await _convertCoordinatesToAddress(position);
      _calculateDriverPosition();
    } catch (e) {
      setState(() {
        _customerAddress = "Savanna, Nairobi, Kenya";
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
    _deliveryTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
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
  }

  void _makeCall() {
    HapticFeedback.mediumImpact();
    // Implement call functionality
    debugPrint('Calling driver: $_driverName');
  }

  void _goBack() {
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  @override
  void dispose() {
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
      backgroundColor: const Color(0xFFE8F4FD),
      body: SafeArea(
        child: Stack(
          children: [
            // Track Order Screen (shows first for 2 seconds)
            if (!_showMap)
              SlideTransition(
                position: _slideAnimation,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: _buildTrackOrderScreen(),
                ),
              ),

            // Live Map Screen (shows after transition)
            if (_showMap)
              FadeTransition(
                opacity: _mapOpacityAnimation,
                child: _buildLiveMapScreen(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackOrderScreen() {
    return Column(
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
                      color: Color(0xFF2C3E50),
                      size: 18,
                    ),
                  ),
                ),
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Track Order',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                ),
              ),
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
                child: const Icon(
                  Icons.content_copy,
                  color: Color(0xFF2C3E50),
                  size: 18,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Driver Animation Circle (smaller mascot)
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 30,
                      offset: const Offset(0, 15),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF7B2F).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.motorcycle,
                      size: 36,
                      color: Color(0xFFFF7B2F),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // "You" indicator
              Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: Color(0xFF2196F3),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'You',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 60),

              // Arrival Time
              Text(
                'Arriving in $_deliveryMinutes min',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2C3E50),
                ),
              ),

              const SizedBox(height: 40),

              // Driver Info Card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF7B2F).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Color(0xFFFF7B2F),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _driverName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          Text(
                            'Driver • ${_driverDistance.toStringAsFixed(1)} km away',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF7F8C8D),
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _makeCall,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Call',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Location Info Card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Color(0xFF2196F3),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Your address: $_customerAddress',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.home_work,
                          color: Color(0xFFFF7B2F),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Driver address: $_driverAddress',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF7F8C8D),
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

  Widget _buildLiveMapScreen() {
    return Column(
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
                      color: Color(0xFF2C3E50),
                      size: 18,
                    ),
                  ),
                ),
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Live Map',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                ),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF7B2F),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF7B2F).withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.visibility,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ],
          ),
        ),

        // Map Container
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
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
                  // Mock Map Background
                  Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFE8F5E8),
                          Color(0xFFF0F8F0),
                        ],
                      ),
                    ),
                    child: CustomPaint(
                      painter: MapPainter(),
                    ),
                  ),

                  // Driver Motorcycle Icon (smaller, positioned about 1km away)
                  Positioned(
                    top: 60,
                    left: 60,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF7B2F),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.motorcycle,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),

                  // Customer Location (Blue Pin)
                  Positioned(
                    bottom: 120,
                    right: 80,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2196F3),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                  ),

                  // Map Labels
                  const Positioned(
                    top: 100,
                    left: 40,
                    child: Text(
                      'Wangige',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                  ),
                  const Positioned(
                    bottom: 200,
                    left: 80,
                    child: Text(
                      'Nairobi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 80,
                    right: 40,
                    child: Text(
                      'New NJ\nTown',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF7F8C8D),
                      ),
                    ),
                  ),

                  // Road indicators
                  Positioned(
                    top: 120,
                    left: 20,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Color(0xFF4CAF50),
                        borderRadius: BorderRadius.all(Radius.circular(4)),
                      ),
                      child: const Text(
                        'A104',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  // Google attribution
                  const Positioned(
                    bottom: 10,
                    left: 10,
                    child: Text(
                      'Google',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF667085),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Arrival Time
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Arriving in $_deliveryMinutes min',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2C3E50),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Driver Info Card
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF7B2F).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.person,
                  color: Color(0xFFFF7B2F),
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _driverName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    Text(
                      'Driver • ${_driverDistance.toStringAsFixed(1)} km away',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF7F8C8D),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _makeCall,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF7B2F), Color(0xFFFFA726)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Call',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Address Information
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on,
                    color: Color(0xFF2196F3),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Your address: $_customerAddress',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.home_work,
                    color: Color(0xFFFF7B2F),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Driver address: $_driverAddress',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF7F8C8D),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 30),
      ],
    );
  }
}

// Custom painter to draw map-like roads and areas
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
