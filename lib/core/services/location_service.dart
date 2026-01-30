import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

/// Location service for GPS-based delivery
/// Automatically fetches customer's current location at app startup
class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Position? _currentPosition;
  String? _currentAddress;
  bool _isInitialized = false;

  /// Get current GPS position
  Position? get currentPosition => _currentPosition;

  /// Get formatted address from current position
  String? get currentAddress => _currentAddress;

  /// Check if location has been initialized
  bool get isInitialized => _isInitialized;

  /// Initialize location service - call this at app startup
  Future<bool> initialize() async {
    try {
      print('📍 Initializing location service...');

      // Check if location services are enabled
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('❌ Location services are disabled');
        return false;
      }

      // Check and request location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        print('⚠️ Location permission denied, requesting...');
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('❌ Location permission denied by user');
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('❌ Location permissions are permanently denied');
        return false;
      }

      // Get current position
      print('🔄 Fetching current GPS location...');
      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      print('✅ GPS location obtained: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}');

      // Get address from coordinates
      await _updateAddressFromPosition();

      _isInitialized = true;
      print('✅ Location service initialized successfully');
      return true;
    } catch (e) {
      print('❌ Failed to initialize location service: $e');
      return false;
    }
  }

  /// Refresh current location
  Future<bool> refreshLocation() async {
    try {
      print('🔄 Refreshing GPS location...');

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      print('✅ GPS location updated: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}');

      await _updateAddressFromPosition();
      return true;
    } catch (e) {
      print('❌ Failed to refresh location: $e');
      return false;
    }
  }

  /// Get formatted address from coordinates using reverse geocoding
  Future<void> _updateAddressFromPosition() async {
    if (_currentPosition == null) return;

    try {
      print('🔄 Reverse geocoding coordinates...');

      final placemarks = await placemarkFromCoordinates(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        _currentAddress = _formatAddress(place);
        print('✅ Address resolved: $_currentAddress');
      } else {
        _currentAddress = 'Location: ${_currentPosition!.latitude.toStringAsFixed(6)}, ${_currentPosition!.longitude.toStringAsFixed(6)}';
        print('⚠️ No address found, using coordinates');
      }
    } catch (e) {
      print('❌ Failed to get address from coordinates: $e');
      _currentAddress = 'Location: ${_currentPosition!.latitude.toStringAsFixed(6)}, ${_currentPosition!.longitude.toStringAsFixed(6)}';
    }
  }

  /// Format placemark into readable address
  String _formatAddress(Placemark place) {
    final parts = <String>[];

    if (place.street != null && place.street!.isNotEmpty) {
      parts.add(place.street!);
    }
    if (place.subLocality != null && place.subLocality!.isNotEmpty) {
      parts.add(place.subLocality!);
    }
    if (place.locality != null && place.locality!.isNotEmpty) {
      parts.add(place.locality!);
    }
    if (place.country != null && place.country!.isNotEmpty) {
      parts.add(place.country!);
    }

    return parts.isNotEmpty ? parts.join(', ') : 'Unknown Location';
  }

  /// Check location permissions status
  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  /// Request location permissions
  Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  /// Open app settings for location permissions
  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }
}
