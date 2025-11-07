import '../config/api_config.dart';
import 'api_service.dart';

/// Order service for handling order-related operations
class OrderService {
  static final OrderService _instance = OrderService._internal();
  factory OrderService() => _instance;
  OrderService._internal();

  final ApiService _apiService = ApiService();

  /// Get order history for current user
  Future<List<OrderHistoryItem>> getOrderHistory() async {
    try {
      final response = await _apiService.get(
        ApiConfig.getOrderUrl(ApiConfig.orderHistoryEndpoint),
        requiresAuth: true,
      );

      if (response['success'] == true && response['orders'] != null) {
        final ordersData = response['orders'] as List;
        return ordersData.map((order) => OrderHistoryItem.fromJson(order)).toList();
      } else if (response['data'] != null) {
        final ordersData = response['data'] as List;
        return ordersData.map((order) => OrderHistoryItem.fromJson(order)).toList();
      }
      
      return [];
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to get order history: ${e.toString()}');
    }
  }

  /// Create a new order
  Future<OrderResponse> createOrder({
    required String gasType,
    required String gasWeight,
    required double price,
    required double deliveryFee,
    required String deliveryAddress,
    String? notes,
  }) async {
    try {
      print('🛒 OrderService: Starting order creation...');
      print('🛒 OrderService: URL = ${ApiConfig.getOrderUrl(ApiConfig.createOrderEndpoint)}');
      
      final requestData = {
        'gas_type': gasType,
        'gas_weight': gasWeight,
        'price': price,
        'delivery_fee': deliveryFee,
        'delivery_address': deliveryAddress,
        'notes': notes,
      };
      print('🛒 OrderService: Request data = $requestData');
      
      final response = await _apiService.post(
        ApiConfig.getOrderUrl(ApiConfig.createOrderEndpoint),
        requestData,
        requiresAuth: true,
      );

      print('🛒 OrderService: Raw response = $response');
      print('🛒 OrderService: Response type = ${response.runtimeType}');
      print('🛒 OrderService: Response success = ${response['success']}');
      print('🛒 OrderService: Response message = ${response['message']}');
      print('🛒 OrderService: Response order = ${response['order']}');
      print('🛒 OrderService: Response order type = ${response['order']?.runtimeType}');

      // Defensive parsing - ensure we have a valid response structure
      if (response is! Map<String, dynamic>) {
        print('🛒 OrderService: Invalid response format, wrapping in error response');
        return OrderResponse(success: false, message: 'Invalid response format from server');
      }

      // Create order response, properly extracting order from backend
      final orderData = response['order'];
      OrderHistoryItem? parsedOrder;

      if (orderData != null) {
        print('🛒 OrderService: Parsing order data = $orderData');
        try {
          parsedOrder = OrderHistoryItem.fromJson(orderData);
          print('🛒 OrderService: Successfully parsed order with ID = ${parsedOrder.id}');
        } catch (e) {
          print('🛒 OrderService: Failed to parse order data: $e');
        }
      } else {
        print('🛒 OrderService: No order data in response');
      }

      final orderResponse = OrderResponse(
        success: response['success'] == true,
        message: response['message']?.toString(),
        order: parsedOrder,
      );

      print('🛒 OrderService: Created OrderResponse = success: ${orderResponse.success}, message: ${orderResponse.message}, order ID: ${orderResponse.order?.id}');

      return orderResponse;
    } on ApiException catch (e) {
      print('🛒 OrderService: ApiException caught = $e');
      // Convert ApiException to OrderResponse for consistent handling
      return OrderResponse(success: false, message: e.message);
    } catch (e) {
      print('🛒 OrderService: General exception caught = $e');
      // Convert all exceptions to OrderResponse for consistent handling
      return OrderResponse(success: false, message: 'Failed to create order: ${e.toString()}');
    }
  }
}

/// Order history item model
class OrderHistoryItem {
  final String id;
  final String gasType;
  final String gasWeight;
  final double price;
  final double deliveryFee;
  final String deliveryAddress;
  final String status;
  final DateTime createdAt;
  final String? notes;

  OrderHistoryItem({
    required this.id,
    required this.gasType,
    required this.gasWeight,
    required this.price,
    required this.deliveryFee,
    required this.deliveryAddress,
    required this.status,
    required this.createdAt,
    this.notes,
  });

  factory OrderHistoryItem.fromJson(Map<String, dynamic> json) {
    return OrderHistoryItem(
      id: json['id'] ?? json['order_id'] ?? '',
      gasType: json['gas_type'] ?? json['gasType'] ?? '',
      gasWeight: json['gas_weight'] ?? json['gasWeight'] ?? '',
      price: _parseToDouble(json['price'] ?? json['total'] ?? 0.0),
      deliveryFee: _parseToDouble(json['delivery_fee'] ?? json['deliveryFee'] ?? 0.0),
      deliveryAddress: json['delivery_address'] ?? json['location'] ?? '',
      status: json['status'] ?? 'Unknown',
      createdAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
      notes: json['notes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'gas_type': gasType,
      'gas_weight': gasWeight,
      'price': price,
      'delivery_fee': deliveryFee,
      'delivery_address': deliveryAddress,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'notes': notes,
    };
  }

  // Convert to the format expected by the UI
  Map<String, dynamic> toUiFormat() {
    return {
      'id': id,
      'gasType': gasType,
      'gasWeight': gasWeight,
      'price': price,
      'deliveryFee': deliveryFee,
      'location': deliveryAddress,
      'date': createdAt,
      'status': status,
      'notes': notes,
    };
  }

  /// Helper method to safely parse string or number to double
  static double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }
}

/// Order response model
class OrderResponse {
  final bool success;
  final String? message;
  final OrderHistoryItem? order;

  OrderResponse({
    required this.success,
    this.message,
    this.order,
  });

  factory OrderResponse.fromJson(Map<String, dynamic> json) {
    return OrderResponse(
      success: json['success'] ?? false,
      message: json['message'],
      order: json['order'] != null ? OrderHistoryItem.fromJson(json['order']) : null,
    );
  }
}