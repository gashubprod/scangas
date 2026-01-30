import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' hide Position;
import 'package:geolocator/geolocator.dart' as geo;
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'payment_screen.dart'; // Assuming this file exists for navigation
import 'dart:ui' as ui;

// ENTERPRISE UBER-LIKE IMPORTS
import '../core/services/order_tracking_service.dart';
import '../core/services/api_service.dart';
import '../core/config/mapbox_config.dart';
import '../core/config/api_config.dart';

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

  String _driverName = "Your Driver"; // Will be populated from orderData
  String? _driverPhone; // Driver phone from orderData
  String? _driverId; // Driver ID from orderData
  double _driverDistance = 1.0;
  double _driverHeading = 0.0; // Driver direction for icon rotation
  String _customerAddress = "Getting location...";
  String _driverAddress = "19 Mogotio Rd, Nairobi";

  // Driver position (about 1km from customer)
  double _driverLatitude = -1.2921;
  double _driverLongitude = 36.8219;

  // Customer position (default Nairobi coordinates)
  double _customerLatitude = -1.2841;
  double _customerLongitude = 36.8155;

  MapboxMap? _mapboxMap;
  PointAnnotationManager? _pointAnnotationManager;
  PolylineAnnotationManager? _polylineAnnotationManager;
  List<Position> _routeCoordinates = []; // Store route from Mapbox Directions API

  bool _locationLoaded = false;

  // ENTERPRISE UBER-LIKE REAL-TIME TRACKING
  late OrderTrackingService _trackingService;
  StreamSubscription<OrderStatusUpdate>? _orderStatusSubscription;
  StreamSubscription<DriverUpdate>? _driverUpdateSubscription;
  StreamSubscription<DriverLocationUpdate>? _locationSubscription;
  StreamSubscription<String>? _connectionSubscription;

  String _orderStatus = 'confirmed';
  String _statusMessage = 'Looking for a driver near you...';
  bool _driverFound = false;
  bool _driverArrived = false; // Flag to prevent multiple arrival triggers
  String? _currentOrderId;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _initializeRealTimeTracking(); // ENTERPRISE UBER-LIKE TRACKING
    _initializeTracking();
  }

  /// Initialize ENTERPRISE UBER-LIKE real-time tracking
  void _initializeRealTimeTracking() {
    _trackingService = OrderTrackingService.instance;

    // Debug: Print entire order data
    print('📋 ========== TRACKING SCREEN INIT ==========');
    print('📋 Full orderData: ${widget.orderData}');

    // Extract order ID and driver details from order data
    _currentOrderId = widget.orderData?['id']?.toString();
    print('📋 Extracted order ID: $_currentOrderId');

    // Get driver details passed from order status screen
    final driverName = widget.orderData?['driver_name']?.toString();
    final driverPhone = widget.orderData?['driver_phone']?.toString();
    final driverId = widget.orderData?['driver_id']?.toString();

    if (driverName != null && driverName.isNotEmpty) {
      _driverName = driverName;
      print('👤 Driver name from order: $_driverName');
    }
    if (driverPhone != null && driverPhone.isNotEmpty) {
      _driverPhone = driverPhone;
      print('📞 Driver phone from order: $_driverPhone');
    }
    if (driverId != null) {
      _driverId = driverId;
      _driverFound = true; // Driver was already accepted
      print('🆔 Driver ID from order: $_driverId');
    }

    // Extract delivery coordinates from order data (may be null)
    final deliveryLat = widget.orderData?['delivery_latitude'];
    final deliveryLng = widget.orderData?['delivery_longitude'];
    if (deliveryLat != null && deliveryLng != null) {
      _customerLatitude = deliveryLat is String ? double.parse(deliveryLat) : deliveryLat.toDouble();
      _customerLongitude = deliveryLng is String ? double.parse(deliveryLng) : deliveryLng.toDouble();
      print('📍 Customer delivery location (from orderData): $_customerLatitude, $_customerLongitude');
    } else {
      // Coordinates not in orderData, fetch from backend
      print('⚠️ No coordinates in orderData, fetching from backend...');
      _fetchDeliveryCoordinatesFromBackend();
    }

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

      // Listen for REAL-TIME driver location updates from tracking service
      _locationSubscription = _trackingService.locationUpdates.listen((locationUpdate) {
        print('📍 REAL-TIME LOCATION: lat=${locationUpdate.lat}, lng=${locationUpdate.lng}, speed=${locationUpdate.speedKph}');
        if (mounted) {
          _handleRealTimeLocationUpdate(locationUpdate);
        }
      });
    } else {
      print('⚠️ No order ID found, using simulated tracking');
    }
  }

  /// Fetch delivery coordinates from backend API
  Future<void> _fetchDeliveryCoordinatesFromBackend() async {
    try {
      if (_currentOrderId == null) {
        print('❌ No order ID to fetch coordinates');
        return;
      }

      final apiService = ApiService();
      await apiService.initialize();

      // 1. Fetch order details to get customer_address_id
      print('📡 Fetching order details from backend...');
      final orderUrl = '${ApiConfig.orderServiceUrl}/v1/orders/$_currentOrderId';
      final orderResponse = await http.get(
        Uri.parse(orderUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${apiService.authToken}',
        },
      );

      if (orderResponse.statusCode == 200) {
        final orderData = json.decode(orderResponse.body);
        final addressId = orderData['data']?['customer_address_id'];
        print('📡 Got address ID: $addressId');

        if (addressId != null) {
          // 2. Fetch address details to get GPS coordinates
          print('📡 Fetching address details from backend...');
          final addressUrl = '${ApiConfig.authServiceUrl}/addresses';
          final addressResponse = await http.get(
            Uri.parse(addressUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${apiService.authToken}',
            },
          );

          if (addressResponse.statusCode == 200) {
            final addressData = json.decode(addressResponse.body);
            final addresses = addressData['data']?['addresses'] as List?;

            if (addresses != null) {
              // Find the address matching the order's customer_address_id
              final address = addresses.firstWhere(
                (addr) => addr['id'] == addressId,
                orElse: () => null,
              );

              if (address != null && address['latitude'] != null && address['longitude'] != null) {
                setState(() {
                  _customerLatitude = (address['latitude'] is String)
                    ? double.parse(address['latitude'])
                    : address['latitude'].toDouble();
                  _customerLongitude = (address['longitude'] is String)
                    ? double.parse(address['longitude'])
                    : address['longitude'].toDouble();
                });
                print('✅ Fetched delivery coordinates from backend: $_customerLatitude, $_customerLongitude');

                // Recalculate distance with correct coordinates
                _calculateDistance();

                // Reinitialize map with correct coordinates
                if (_mapboxMap != null) {
                  _fitCameraToBounds();
                }
              } else {
                print('⚠️ Address found but no GPS coordinates');
              }
            }
          } else {
            print('❌ Failed to fetch address: ${addressResponse.statusCode}');
          }
        } else {
          print('⚠️ No customer_address_id in order');
        }
      } else {
        print('❌ Failed to fetch order: ${orderResponse.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching coordinates from backend: $e');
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
        // Update the map marker with new position
        _updateDriverMarker();
      }

      // Update ETA if available
      if (driverUpdate.estimatedArrival != null) {
        _deliveryMinutes = driverUpdate.estimatedArrival!.round();
      }
    });
  }

  /// Handle REAL-TIME driver location updates from tracking service
  void _handleRealTimeLocationUpdate(DriverLocationUpdate location) {
    setState(() {
      // Update driver position with real coordinates
      _driverLatitude = location.lat;
      _driverLongitude = location.lng;
      _driverHeading = location.headingDeg ?? 0.0; // Update heading for icon rotation
      _driverFound = true;

      // Calculate actual distance
      final distanceMeters = Geolocator.distanceBetween(
        _driverLatitude,
        _driverLongitude,
        _customerLatitude,
        _customerLongitude,
      );
      _driverDistance = distanceMeters / 1000; // Convert to km

      // Calculate REAL ETA based on actual speed
      _deliveryMinutes = location.calculateEtaMinutes(_driverDistance).round();
      if (_deliveryMinutes < 1) _deliveryMinutes = 1;

      print('📊 Distance: ${_driverDistance.toStringAsFixed(2)} km, ETA: $_deliveryMinutes min, Speed: ${location.speedKph ?? 'N/A'} km/h, Heading: ${_driverHeading}°');

      // Update map marker with new position
      _updateDriverMarker();

      // Check if driver has arrived (within 30 meters)
      if (distanceMeters <= 30) {
        _onDriverArrived();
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

    // Check if driver has arrived (within 30 meters)
    if (distance <= 30) {
      _onDriverArrived();
    }
  }

  /// Called when driver arrives at customer location
  void _onDriverArrived() {
    // Prevent multiple calls
    if (!mounted || _driverArrived) return;
    _driverArrived = true;

    print('🎉 Driver has arrived! Distance: ${_driverDistance * 1000} meters');

    // Show arrival notification
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text('$_driverName has arrived!'),
          ],
        ),
        backgroundColor: const Color(0xFF00AE04),
        duration: const Duration(seconds: 2),
      ),
    );

    // Navigate to payment screen after showing the notification
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _goToPaymentScreen();
      }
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

  /// Called when Mapbox map is created
  void _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;

    // Create annotation managers
    _pointAnnotationManager = await mapboxMap.annotations.createPointAnnotationManager();
    _polylineAnnotationManager = await mapboxMap.annotations.createPolylineAnnotationManager();

    // Wait for map to be ready
    await Future.delayed(const Duration(milliseconds: 300));

    // Add markers and route line
    await _addMapMarkers();
    await _drawRouteLine();
  }

  /// Add markers to the map (Uber-style with icon markers)
  Future<void> _addMapMarkers() async {
    if (_pointAnnotationManager == null) return;

    // Clear all existing markers first
    await _pointAnnotationManager!.deleteAll();

    // Customer marker - GREEN dot
    await _pointAnnotationManager!.create(
      PointAnnotationOptions(
        geometry: Point(
          coordinates: Position(_customerLongitude, _customerLatitude),
        ),
        textField: "●\n(you)",
        textSize: 24.0,
        textColor: 0xFF00C853,  // Bright green
        textHaloColor: 0xFFFFFFFF,
        textHaloWidth: 2.0,
        textAnchor: TextAnchor.CENTER,
      ),
    );

    // Rider marker - BLUE dot
    await _pointAnnotationManager!.create(
      PointAnnotationOptions(
        geometry: Point(
          coordinates: Position(_driverLongitude, _driverLatitude),
        ),
        textField: "●\n(Rider)",
        textSize: 24.0,
        textColor: 0xFF2962FF,  // Bright blue
        textHaloColor: 0xFFFFFFFF,
        textHaloWidth: 2.0,
        textAnchor: TextAnchor.CENTER,
      ),
    );

    // Auto-fit camera to show both markers
    await _fitCameraToBounds();
  }

  /// Fetch actual route from Mapbox Directions API (Google Maps style)
  Future<void> _fetchRoute() async {
    try {
      final url = 'https://api.mapbox.com/directions/v5/mapbox/driving/'
          '${_driverLongitude},${_driverLatitude};${_customerLongitude},${_customerLatitude}'
          '?geometries=geojson&access_token=${MapboxConfig.accessToken}';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final coordinates = data['routes'][0]['geometry']['coordinates'] as List;
          _routeCoordinates = coordinates.map((coord) =>
            Position(coord[0] as double, coord[1] as double)
          ).toList();
          print('✅ Route fetched: ${_routeCoordinates.length} points');
        }
      }
    } catch (e) {
      print('❌ Error fetching route: $e');
      // Fallback to straight line
      _routeCoordinates = [
        Position(_driverLongitude, _driverLatitude),
        Position(_customerLongitude, _customerLatitude),
      ];
    }
  }

  /// Draw route line between driver and customer (Google Maps style - following roads)
  Future<void> _drawRouteLine() async {
    if (_polylineAnnotationManager == null) return;

    // Fetch actual route from Mapbox Directions API
    await _fetchRoute();

    // Clear existing route lines
    await _polylineAnnotationManager!.deleteAll();

    // Create a line following the actual route
    if (_routeCoordinates.isNotEmpty) {
      await _polylineAnnotationManager!.create(
        PolylineAnnotationOptions(
          geometry: LineString(coordinates: _routeCoordinates),
          lineColor: 0xFF1E88E5,  // Blue route line (ARGB format)
          lineWidth: 5.0,  // Thick line
          lineOpacity: 0.8,  // Slightly transparent
        ),
      );
    }
  }

  /// Auto-fit camera to show both customer and driver markers
  Future<void> _fitCameraToBounds() async {
    if (_mapboxMap == null) return;

    try {
      // Calculate bounds
      final minLat = _customerLatitude < _driverLatitude ? _customerLatitude : _driverLatitude;
      final maxLat = _customerLatitude > _driverLatitude ? _customerLatitude : _driverLatitude;
      final minLng = _customerLongitude < _driverLongitude ? _customerLongitude : _driverLongitude;
      final maxLng = _customerLongitude > _driverLongitude ? _customerLongitude : _driverLongitude;

      // Add padding (0.001 degrees ≈ 111 meters)
      final padding = 0.003;

      // Calculate center point
      final centerLat = (minLat + maxLat) / 2;
      final centerLng = (minLng + maxLng) / 2;

      // Calculate appropriate zoom based on distance
      final latDiff = (maxLat - minLat) + (padding * 2);
      final lngDiff = (maxLng - minLng) + (padding * 2);
      final maxDiff = latDiff > lngDiff ? latDiff : lngDiff;

      double zoom;
      if (maxDiff < 0.01) zoom = 15.0;
      else if (maxDiff < 0.02) zoom = 14.0;
      else if (maxDiff < 0.05) zoom = 13.0;
      else zoom = 12.0;

      await _mapboxMap!.flyTo(
        CameraOptions(
          center: Point(coordinates: Position(centerLng, centerLat)),
          zoom: zoom,
        ),
        MapAnimationOptions(duration: 1000),
      );
    } catch (e) {
      print('❌ Error fitting camera: $e');
    }
  }

  /// Update driver marker position on map (Uber-style animation)
  Future<void> _updateDriverMarker() async {
    if (_mapboxMap == null || _pointAnnotationManager == null) return;

    // Clear and recreate markers with updated positions
    await _pointAnnotationManager!.deleteAll();
    await _addMapMarkers();

    // Redraw route line with new driver position
    await _drawRouteLine();

    // Auto-fit camera is already called in _addMapMarkers
    // No need to manually center - the bounds will adjust automatically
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
    // Don't auto-navigate to payment - wait for driver arrival
    // Payment screen will be triggered when driver is within 50 meters of customer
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

      geo.Position position = await Geolocator.getCurrentPosition(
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

  Future<void> _convertCoordinatesToAddress(geo.Position position) async {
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
    // NOTE: Real-time location updates from tracking service will override
    // the ETA and distance calculations. This countdown is now just a fallback
    // visual indicator when real tracking data is not yet available.
    _deliveryTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      // Only decrement if we haven't received real location updates recently
      // The real ETA is calculated in _handleRealTimeLocationUpdate()
      if (mounted && !_trackingService.isTrackingConnected) {
        setState(() {
          if (_deliveryMinutes > 1) {
            _deliveryMinutes--;
          }
        });
      }
    });
  }

  void _makeCall() async {
    final phoneToCall = _driverPhone ?? '+254722222222'; // Use driver phone or fallback
    final Uri url = Uri(scheme: 'tel', path: phoneToCall);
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
            cylinderImage: orderData['image'] ?? 'assets/images/gas_cylinder.png',
            cylinderSize: orderData['weight'] ?? '6kg',
            price: _safeToDouble(orderData['price'], 1500.0),
            deliveryFee: _safeToDouble(orderData['deliveryFee'], 200.0),
            orderId: orderData['id']?.toString(),
            customerId: orderData['customer_id']?.toString(),
            vendorId: orderData['vendor_id']?.toString() ?? '00000000-0000-0000-0000-000000000001',
            gasType: orderData['gasType']?.toString(),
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
    _locationSubscription?.cancel();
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
              child: MapWidget(
                key: const ValueKey("mapWidget"),
                mapOptions: MapOptions(
                  pixelRatio: MediaQuery.of(context).devicePixelRatio,
                ),
                cameraOptions: CameraOptions(
                  center: Point(
                    coordinates: Position(
                      _customerLongitude,
                      _customerLatitude,
                    ),
                  ),
                  zoom: 14.0,
                ),
                styleUri: MapboxStyles.MAPBOX_STREETS,
                onMapCreated: _onMapCreated,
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

