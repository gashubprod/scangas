import 'package:flutter/foundation.dart';
import '../core/services/order_service.dart';
import '../core/services/api_service.dart';

/// Provider for managing order state
/// Uses ChangeNotifier for state management following Flutter best practices
class OrderProvider with ChangeNotifier {
  final OrderService _orderService;

  List<OrderHistoryItem> _orderHistory = [];
  OrderHistoryItem? _currentOrder;
  bool _isLoading = false;
  bool _isCreatingOrder = false;
  String? _error;

  OrderProvider({OrderService? orderService})
      : _orderService = orderService ?? OrderService();

  // Getters
  List<OrderHistoryItem> get orderHistory => _orderHistory;
  OrderHistoryItem? get currentOrder => _currentOrder;
  bool get isLoading => _isLoading;
  bool get isCreatingOrder => _isCreatingOrder;
  String? get error => _error;
  bool get hasOrders => _orderHistory.isNotEmpty;
  OrderHistoryItem? get lastOrder => _orderHistory.isNotEmpty ? _orderHistory.first : null;

  /// Load order history
  Future<void> loadOrderHistory() async {
    _setLoading(true);
    _clearError();

    try {
      final orders = await _orderService.getOrderHistory();
      _orderHistory = orders;
    } catch (e) {
      _setError('Failed to load order history');
      if (kDebugMode) {
        print('Order history error: $e');
      }
      _orderHistory = [];
    } finally {
      _setLoading(false);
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
    _isCreatingOrder = true;
    _clearError();
    notifyListeners();

    try {
      final response = await _orderService.createOrder(
        gasType: gasType,
        gasWeight: gasWeight,
        price: price,
        deliveryFee: deliveryFee,
        deliveryAddress: deliveryAddress,
        notes: notes,
      );

      if (response.success && response.order != null) {
        _currentOrder = response.order;
        // Refresh order history to include the new order
        await loadOrderHistory();
      }

      return response;
    } on ApiException catch (e) {
      _setError(e.message);
      rethrow;
    } catch (e) {
      _setError('Failed to create order');
      if (kDebugMode) {
        print('Create order error: $e');
      }
      throw ApiException('Failed to create order. Please try again.');
    } finally {
      _isCreatingOrder = false;
      notifyListeners();
    }
  }

  /// Reorder a previous order
  Future<OrderResponse> reorder(OrderHistoryItem order) async {
    return createOrder(
      gasType: order.gasType,
      gasWeight: order.gasWeight,
      price: order.price,
      deliveryFee: order.deliveryFee,
      deliveryAddress: order.deliveryAddress,
      notes: 'Reorder of ${order.id}',
    );
  }

  /// Clear current order
  void clearCurrentOrder() {
    _currentOrder = null;
    notifyListeners();
  }

  /// Clear error message
  void _clearError() {
    _error = null;
  }

  /// Set loading state
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Set error message
  void _setError(String message) {
    _error = message;
    notifyListeners();
  }

  /// Reset provider state
  void reset() {
    _orderHistory = [];
    _currentOrder = null;
    _isLoading = false;
    _isCreatingOrder = false;
    _error = null;
    notifyListeners();
  }
}
