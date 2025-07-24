import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:math';

// Models
class DriverInfo {
  final String name;
  final String phone;
  final double latitude;
  final double longitude;

  const DriverInfo({
    required this.name,
    required this.phone,
    required this.latitude,
    required this.longitude,
  });
}

class LocationData {
  final Position? position;
  final String? address;
  final bool isLoading;
  final String? error;

  const LocationData({
    this.position,
    this.address,
    this.isLoading = false,
    this.error,
  });

  LocationData copyWith({
    Position? position,
    String? address,
    bool? isLoading,
    String? error,
  }) {
    return LocationData(
      position: position ?? this.position,
      address: address ?? this.address,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

// Constants
class AppConstants {
  static const Duration animationDuration = Duration(seconds: 2);
  static const Duration fadeAnimationDuration = Duration(milliseconds: 800);
  static const Duration countdownInterval = Duration(minutes: 1);
  static const Duration locationTimeout = Duration(seconds: 10);

  static const double mapPadding = 0.01;
  static const double mapBounds = 100.0;
  static const Size iconSize = Size(64, 64);

  // Colors
  static const Color primaryColor = Color(0xFF2C3E50);
  static const Color accentColor = Color(0xFFFF7B2F);
  static const Color backgroundColor = Color(0xFFE8F4FD);
  static const Color secondaryTextColor = Color(0xFF7F8C8D);
  static const Color blueColor = Color(0xFF2196F3);

  // Mock data (replace with API calls when backend is ready)
  static const DriverInfo mockDriver = DriverInfo(
    name: "James",
    phone: "+254700000000",
    latitude: -1.2674,
    longitude: 36.8103,
  );

  static const int initialArrivalMinutes = 4;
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
  // Animation Controllers
  late AnimationController _bikeAnimationController;
  late AnimationController _fadeController;
  late Animation<double> _bikeAnimation;
  late Animation<double> _fadeAnimation;

  // Map Related
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  BitmapDescriptor? _driverIcon;

  // Location Data
  LocationData _customerLocation = const LocationData(isLoading: true);
  LocationData _driverLocation = const LocationData();

  // Driver Info
  final DriverInfo _driver = AppConstants.mockDriver;

  // Timer and State
  int _arrivalMinutes = AppConstants.initialArrivalMinutes;
  Timer? _countdownTimer;
  bool _showMap = false;

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  @override
  void dispose() {
    _disposeResources();
    super.dispose();
  }

  // Initialization Methods
  void _initializeScreen() {
    _setupAnimations();
    _loadDriverIcon();
    _getCurrentLocation();
    _startCountdown();
    _getDriverAddress();
  }

  void _setupAnimations() {
    _bikeAnimationController = AnimationController(
      duration: AppConstants.animationDuration,
      vsync: this,
    );

    _fadeController = AnimationController(
      duration: AppConstants.fadeAnimationDuration,
      vsync: this,
    );

    _bikeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
          parent: _bikeAnimationController, curve: Curves.easeInOut),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    _bikeAnimationController.repeat(reverse: true);
    _fadeController.forward();
  }

  Future<void> _loadDriverIcon() async {
    try {
      final BitmapDescriptor icon = await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: AppConstants.iconSize),
        'assets/bike_mascot.png',
      );
      setState(() {
        _driverIcon = icon;
        _updateMarkers();
      });
    } catch (e) {
      // Use default icon if asset loading fails
      setState(() {
        _driverIcon =
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
        _updateMarkers();
      });
    }
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(AppConstants.countdownInterval, (timer) {
      if (mounted && _arrivalMinutes > 0) {
        setState(() {
          _arrivalMinutes--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _disposeResources() {
    _bikeAnimationController.dispose();
    _fadeController.dispose();
    _countdownTimer?.cancel();
    _mapController?.dispose();
  }

  // Location Methods
  Future<void> _getCurrentLocation() async {
    try {
      if (!await _checkLocationPermissions()) return;

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: AppConstants.locationTimeout,
      );

      setState(() {
        _customerLocation = _customerLocation.copyWith(
          position: position,
          isLoading: false,
        );
        _updateMarkers();
      });

      await _getAddressFromCoordinates(
        position.latitude,
        position.longitude,
        isCustomer: true,
      );

      if (_mapController != null) {
        _fitMapToMarkers();
      }
    } catch (e) {
      setState(() {
        _customerLocation = _customerLocation.copyWith(
          isLoading: false,
          error: 'Unable to get location: $e',
        );
      });
    }
  }

  Future<bool> _checkLocationPermissions() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(() {
        _customerLocation = _customerLocation.copyWith(
          isLoading: false,
          error: 'Location services disabled',
        );
      });
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _customerLocation = _customerLocation.copyWith(
            isLoading: false,
            error: 'Location permission denied',
          );
        });
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _customerLocation = _customerLocation.copyWith(
          isLoading: false,
          error: 'Location permission permanently denied',
        );
      });
      return false;
    }

    return true;
  }

  Future<void> _getAddressFromCoordinates(
    double latitude,
    double longitude, {
    required bool isCustomer,
  }) async {
    try {
      final List<Placemark> placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final address = '${place.street}, ${place.locality}, ${place.country}';

        setState(() {
          if (isCustomer) {
            _customerLocation = _customerLocation.copyWith(address: address);
          } else {
            _driverLocation = _driverLocation.copyWith(address: address);
          }
        });
      }
    } catch (e) {
      final errorAddress = 'Address not found';
      setState(() {
        if (isCustomer) {
          _customerLocation = _customerLocation.copyWith(address: errorAddress);
        } else {
          _driverLocation = _driverLocation.copyWith(address: errorAddress);
        }
      });
    }
  }

  Future<void> _getDriverAddress() async {
    await _getAddressFromCoordinates(
      _driver.latitude,
      _driver.longitude,
      isCustomer: false,
    );
  }

  // Map Methods
  void _updateMarkers() {
    _markers.clear();

    // Driver marker
    _markers.add(
      Marker(
        markerId: const MarkerId('driver'),
        position: LatLng(_driver.latitude, _driver.longitude),
        icon: _driverIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(
          title: _driver.name,
          snippet: 'Your delivery driver',
        ),
      ),
    );

    // Customer marker
    if (_customerLocation.position != null) {
      _markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: LatLng(
            _customerLocation.position!.latitude,
            _customerLocation.position!.longitude,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          infoWindow: const InfoWindow(
            title: 'Your Location',
            snippet: 'Delivery destination',
          ),
        ),
      );
    }
  }

  void _fitMapToMarkers() {
    if (_customerLocation.position == null || _mapController == null) return;

    final double minLat =
        min(_driver.latitude, _customerLocation.position!.latitude);
    final double maxLat =
        max(_driver.latitude, _customerLocation.position!.latitude);
    final double minLng =
        min(_driver.longitude, _customerLocation.position!.longitude);
    final double maxLng =
        max(_driver.longitude, _customerLocation.position!.longitude);

    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat - AppConstants.mapPadding,
              minLng - AppConstants.mapPadding),
          northeast: LatLng(maxLat + AppConstants.mapPadding,
              maxLng + AppConstants.mapPadding),
        ),
        AppConstants.mapBounds,
      ),
    );
  }

  // Utility Methods
  double _calculateDistance() {
    if (_customerLocation.position == null) return 0.0;

    return Geolocator.distanceBetween(
          _customerLocation.position!.latitude,
          _customerLocation.position!.longitude,
          _driver.latitude,
          _driver.longitude,
        ) /
        1000;
  }

  // Action Methods
  Future<void> _callDriver() async {
    HapticFeedback.lightImpact();
    final Uri phoneUri = Uri(scheme: 'tel', path: _driver.phone);

    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        _showErrorSnackBar('Unable to open phone dialer');
      }
    } catch (e) {
      _showErrorSnackBar('Error: $e');
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _cancelOrder() {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildCancelOrderDialog(),
    );
  }

  void _toggleMapView() {
    HapticFeedback.lightImpact();
    setState(() {
      _showMap = !_showMap;
    });
  }

  void _goBack() {
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  // UI Building Methods
  Widget _buildCancelOrderDialog() {
    return Dialog(
      key: UniqueKey(),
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
            _buildDialogIcon(),
            const SizedBox(height: 20),
            _buildDialogTitle(),
            const SizedBox(height: 12),
            _buildDialogDescription(),
            const SizedBox(height: 24),
            _buildDialogButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogIcon() {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.cancel,
        size: 50,
        color: Colors.red,
      ),
    );
  }

  Widget _buildDialogTitle() {
    return const Text(
      'Cancel Order?',
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AppConstants.primaryColor,
      ),
    );
  }

  Widget _buildDialogDescription() {
    return const Text(
      'Are you sure you want to cancel your order? This action cannot be undone.',
      style: TextStyle(
        fontSize: 16,
        color: AppConstants.secondaryTextColor,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildDialogButtons() {
    return Row(
      children: [
        Expanded(child: _buildKeepOrderButton()),
        const SizedBox(width: 12),
        Expanded(child: _buildCancelOrderButton()),
      ],
    );
  }

  Widget _buildKeepOrderButton() {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE9ECEF)),
      ),
      child: TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        ),
        child: const Text(
          'Keep Order',
          style: TextStyle(
            color: AppConstants.primaryColor,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCancelOrderButton() {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextButton(
        onPressed: () {
          Navigator.of(context).pop(); // Close dialog
          Navigator.of(context).pop(); // Go back to previous screen
          // Add more navigation pops if needed based on your app structure
        },
        style: TextButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        ),
        child: const Text(
          'Cancel Order',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _buildBackButton(),
          Expanded(child: _buildAppBarTitle()),
          _buildMapToggleButton(),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return Container(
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
            color: AppConstants.primaryColor,
            size: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildAppBarTitle() {
    return Center(
      child: Text(
        _showMap ? 'Live Map' : 'Track Order',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppConstants.primaryColor,
        ),
      ),
    );
  }

  Widget _buildMapToggleButton() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _showMap ? AppConstants.accentColor : Colors.white,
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
          onTap: _toggleMapView,
          child: Icon(
            _showMap ? Icons.visibility : Icons.map,
            color: _showMap ? Colors.white : AppConstants.primaryColor,
            size: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildMapView() {
    return Container(
      height: 300,
      decoration: BoxDecoration(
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
        child: GoogleMap(
          onMapCreated: (GoogleMapController controller) {
            _mapController = controller;
            if (_customerLocation.position != null) {
              _fitMapToMarkers();
            }
          },
          initialCameraPosition: CameraPosition(
            target: LatLng(_driver.latitude, _driver.longitude),
            zoom: 14.0,
          ),
          markers: _markers,
          myLocationEnabled: false,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          compassEnabled: false,
          mapType: MapType.normal,
        ),
      ),
    );
  }

  Widget _buildIllustrationView() {
    return SizedBox(
      height: 300,
      child: Stack(
        children: [
          _buildBackgroundElements(),
          _buildAnimatedBike(),
          _buildCustomerLocationIndicator(),
          _buildMapToggleOverlay(),
        ],
      ),
    );
  }

  Widget _buildBackgroundElements() {
    return Stack(
      children: [
        Positioned(
          top: 20,
          left: 50,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.3),
              borderRadius: BorderRadius.circular(30),
            ),
          ),
        ),
        Positioned(
          top: 100,
          right: 30,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppConstants.accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: 30,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(40),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedBike() {
    return Center(
      child: AnimatedBuilder(
        animation: _bikeAnimation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(
              sin(_bikeAnimation.value * 2 * pi) * 10,
              cos(_bikeAnimation.value * 2 * pi) * 5,
            ),
            child: GestureDetector(
              onTap: _toggleMapView,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(60),
                  boxShadow: [
                    BoxShadow(
                      color: AppConstants.accentColor.withOpacity(0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 15),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(60),
                  child: Image.asset(
                    'assets/bike_mascot.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: BoxDecoration(
                          color: AppConstants.accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(60),
                        ),
                        child: const Icon(
                          Icons.delivery_dining,
                          size: 60,
                          color: AppConstants.accentColor,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCustomerLocationIndicator() {
    return Positioned(
      bottom: 20,
      right: 40,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppConstants.blueColor,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: AppConstants.blueColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'You',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppConstants.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapToggleOverlay() {
    return Positioned(
      top: 20,
      right: 20,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _toggleMapView,
            child: const Icon(
              Icons.map,
              color: AppConstants.primaryColor,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArrivalTime() {
    return Text(
      'Arriving in $_arrivalMinutes min',
      style: const TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: AppConstants.primaryColor,
      ),
    );
  }

  Widget _buildDriverInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildDriverAvatar(),
          const SizedBox(width: 16),
          _buildDriverInfo(),
          _buildCallButton(),
        ],
      ),
    );
  }

  Widget _buildDriverAvatar() {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: AppConstants.accentColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Image.asset(
          'assets/driver_avatar.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: BoxDecoration(
                color: AppConstants.accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Icon(
                Icons.person,
                size: 30,
                color: AppConstants.accentColor,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDriverInfo() {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _driver.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppConstants.primaryColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Driver • ${_calculateDistance().toStringAsFixed(1)} km away',
            style: const TextStyle(
              fontSize: 14,
              color: AppConstants.secondaryTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallButton() {
    return Container(
      width: 80,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppConstants.accentColor, Color(0xFFFFA726)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppConstants.accentColor.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _callDriver,
          child: const Center(
            child: Text(
              'Call',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationInfo() {
    if (_customerLocation.position == null &&
        _customerLocation.error?.isEmpty != false) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLocationRow(
            icon: Icons.location_on,
            iconColor: AppConstants.blueColor,
            text: _customerLocation.position != null
                ? 'Your address: ${_customerLocation.address ?? 'Getting address...'}'
                : _customerLocation.error ?? 'Getting your precise location...',
          ),
          const SizedBox(height: 8),
          _buildLocationRow(
            icon: Icons.delivery_dining,
            iconColor: AppConstants.accentColor,
            text:
                'Driver address: ${_driverLocation.address ?? 'Getting address...'}',
          ),
        ],
      ),
    );
  }

  Widget _buildLocationRow({
    required IconData icon,
    required Color iconColor,
    required String text,
  }) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppConstants.primaryColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCancelOrderButtonSection() {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppConstants.blueColor,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppConstants.blueColor.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _cancelOrder,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: const Text(
          'Cancel Order',
          style: TextStyle(
            color: AppConstants.blueColor,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        const SizedBox(height: 40),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          child: _showMap
                              ? _buildMapView()
                              : _buildIllustrationView(),
                        ),
                        const SizedBox(height: 20),
                        _buildArrivalTime(),
                        const SizedBox(height: 30),
                        _buildDriverInfoCard(),
                        const SizedBox(height: 30),
                        _buildLocationInfo(),
                        const SizedBox(height: 30),
                        _buildCancelOrderButtonSection(),
                        const SizedBox(height: 30),
                      ],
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
}
