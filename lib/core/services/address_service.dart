import '../config/api_config.dart';
import 'api_service.dart';

/// Address service for managing customer delivery addresses
class AddressService {
  static final AddressService _instance = AddressService._internal();
  factory AddressService() => _instance;
  AddressService._internal();

  final ApiService _apiService = ApiService();

  /// Create or use default address for simple order flow
  Future<String> getOrCreateDefaultAddress({
    required String fullAddress,
    double? latitude,
    double? longitude,
  }) async {
    print('[AddressService] getOrCreateDefaultAddress called with: $fullAddress, lat: $latitude, lng: $longitude');
    try {
      // Try to get existing addresses first
      print('[AddressService] Fetching existing addresses...');
      final addresses = await getAddresses();
      print('[AddressService] Found ${addresses.length} addresses');

      // If user has a default address, use it
      final defaultAddress = addresses.firstWhere(
        (addr) => addr.isDefault,
        orElse: () => addresses.isNotEmpty ? addresses.first : throw Exception('No addresses'),
      );

      print('[AddressService] Returning address ID: ${defaultAddress.id}');
      return defaultAddress.id;
    } catch (e) {
      // No existing addresses, create a new one
      print('[AddressService] Error fetching addresses: $e');
      print('[AddressService] Creating new address...');
      final newAddress = await createAddress(
        label: 'Home',
        fullAddress: fullAddress.isNotEmpty ? fullAddress : 'Current Location',
        latitude: latitude ?? -1.2921, // Use actual GPS or fallback to Nairobi default
        longitude: longitude ?? 36.8219,
      );

      if (newAddress != null) {
        print('[AddressService] New address created with ID: ${newAddress.id}');
        return newAddress.id;
      }

      print('[AddressService] Failed to create address');
      throw ApiException('Failed to create address for order');
    }
  }

  /// Get all customer addresses
  Future<List<CustomerAddress>> getAddresses() async {
    try {
      final response = await _apiService.get(
        ApiConfig.getAuthUrl(ApiConfig.addressesEndpoint),
        requiresAuth: true,
      );

      if (response['data'] != null) {
        final addressesData = response['data'] as List;
        return addressesData.map((addr) => CustomerAddress.fromJson(addr)).toList();
      }

      return [];
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to load addresses');
    }
  }

  /// Create a new address
  Future<CustomerAddress?> createAddress({
    required String label,
    required String fullAddress,
    required double latitude,
    required double longitude,
    String? buildingDetails,
    String? instructions,
  }) async {
    try {
      print('[AddressService] POST /addresses with label=$label, address_line1=$fullAddress');
      final response = await _apiService.post(
        ApiConfig.getAuthUrl(ApiConfig.addressesEndpoint),
        {
          'label': label,
          'address_line1': fullAddress,
          'latitude': latitude,
          'longitude': longitude,
          'delivery_instructions': instructions,
        },
        requiresAuth: true,
      );
      print('[AddressService] Create address response: $response');

      if (response['data'] != null) {
        return CustomerAddress.fromJson(response['data']);
      }

      return null;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to create address');
    }
  }
}

/// Customer address model
class CustomerAddress {
  final String id;
  final String label;
  final String fullAddress;
  final double? latitude;
  final double? longitude;
  final String? buildingDetails;
  final String? deliveryInstructions;
  final bool isDefault;

  CustomerAddress({
    required this.id,
    required this.label,
    required this.fullAddress,
    this.latitude,
    this.longitude,
    this.buildingDetails,
    this.deliveryInstructions,
    this.isDefault = false,
  });

  factory CustomerAddress.fromJson(Map<String, dynamic> json) {
    return CustomerAddress(
      id: json['id'] ?? json['address_id'] ?? '',
      label: json['label'] ?? '',
      fullAddress: json['full_address'] ?? json['address'] ?? '',
      latitude: _parseToDouble(json['latitude']),
      longitude: _parseToDouble(json['longitude']),
      buildingDetails: json['building_details'],
      deliveryInstructions: json['delivery_instructions'],
      isDefault: json['is_default'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'full_address': fullAddress,
      'latitude': latitude,
      'longitude': longitude,
      'building_details': buildingDetails,
      'delivery_instructions': deliveryInstructions,
      'is_default': isDefault,
    };
  }

  static double? _parseToDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
