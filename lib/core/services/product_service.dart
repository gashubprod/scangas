import '../config/api_config.dart';
import 'api_service.dart';

/// Product catalog service for fetching gas brands, sizes, and products
class ProductService {
  static final ProductService _instance = ProductService._internal();
  factory ProductService() => _instance;
  ProductService._internal();

  final ApiService _apiService = ApiService();

  /// Get all available gas brands
  Future<List<GasBrand>> getGasBrands() async {
    try {
      final response = await _apiService.get(
        ApiConfig.getProfileUrl(ApiConfig.catalogBrandsEndpoint),
        requiresAuth: false, // Public reference data
      );

      if (response['data'] != null) {
        final brandsData = response['data'] as List;
        return brandsData.map((brand) => GasBrand.fromJson(brand)).toList();
      }
      
      return [];
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to fetch gas brands: ${e.toString()}');
    }
  }

  /// Get all available cylinder sizes
  Future<List<CylinderSize>> getCylinderSizes() async {
    try {
      final response = await _apiService.get(
        ApiConfig.getProfileUrl(ApiConfig.catalogSizesEndpoint),
        requiresAuth: false, // Public reference data
      );

      if (response['data'] != null) {
        final sizesData = response['data'] as List;
        return sizesData.map((size) => CylinderSize.fromJson(size)).toList();
      }
      
      return [];
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to fetch cylinder sizes: ${e.toString()}');
    }
  }

  /// Get all products filtered by customer's vendor
  /// Multi-vendor architecture: Only returns products from the customer's assigned vendor
  Future<List<Product>> getProducts({String? brandId}) async {
    try {
      String url = ApiConfig.getProfileUrl(ApiConfig.catalogProductsEndpoint);
      if (brandId != null) {
        url += '?brand_id=$brandId';
      }

      final response = await _apiService.get(
        url,
        requiresAuth: true, // REQUIRED: Filters by customer's vendor (tenant_id)
      );

      if (response['data'] != null) {
        final productsData = response['data'] as List;
        return productsData.map((product) => Product.fromJson(product)).toList();
      }
      
      return [];
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to fetch products: ${e.toString()}');
    }
  }

  /// Get a specific product by ID (filtered by customer's vendor)
  Future<Product?> getProductById(String productId) async {
    try {
      final response = await _apiService.get(
        '${ApiConfig.getProfileUrl(ApiConfig.catalogProductsEndpoint)}/$productId',
        requiresAuth: true, // REQUIRED: Ensures product belongs to customer's vendor
      );

      if (response['data'] != null) {
        return Product.fromJson(response['data']);
      }
      
      return null;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Failed to fetch product: ${e.toString()}');
    }
  }
}

/// Gas brand model
class GasBrand {
  final String id;
  final String name;
  final String? logoUrl;

  GasBrand({
    required this.id,
    required this.name,
    this.logoUrl,
  });

  factory GasBrand.fromJson(Map<String, dynamic> json) {
    return GasBrand(
      id: json['brand_id'] ?? '',
      name: json['brand_name'] ?? '',
      logoUrl: json['brand_logo_url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'brand_id': id,
      'brand_name': name,
      'brand_logo_url': logoUrl,
    };
  }
}

/// Cylinder size model
class CylinderSize {
  final String id;
  final String name;
  final double weightKg;

  CylinderSize({
    required this.id,
    required this.name,
    required this.weightKg,
  });

  factory CylinderSize.fromJson(Map<String, dynamic> json) {
    return CylinderSize(
      id: json['size_id'] ?? '',
      name: json['size_name'] ?? '',
      weightKg: (json['weight_kg'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'size_id': id,
      'size_name': name,
      'weight_kg': weightKg,
    };
  }
}

/// Product model
class Product {
  final String id;
  final String brandId;
  final String sizeId;
  final String name;
  final String? imageUrl;
  final double basePrice;
  final double deliveryFee;
  final int? stockQuantity;
  final String? description;
  final bool isAvailable;

  Product({
    required this.id,
    required this.brandId,
    required this.sizeId,
    required this.name,
    this.imageUrl,
    required this.basePrice,
    required this.deliveryFee,
    this.stockQuantity,
    this.description,
    required this.isAvailable,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['product_id'] ?? '',
      brandId: json['brand_id'] ?? '',
      sizeId: json['size_id'] ?? '',
      name: json['product_name'] ?? '',
      imageUrl: json['product_image_url'],
      basePrice: (json['base_price'] ?? 0.0).toDouble(),
      deliveryFee: (json['delivery_fee'] ?? 0.0).toDouble(),
      stockQuantity: json['stock_quantity']?.toInt(),
      description: json['description'],
      isAvailable: json['is_available'] ?? true,
    );
  }

  // Derived properties for compatibility
  String get brandName {
    // Extract brand name from product name
    final nameParts = name.split(' ');
    if (nameParts.isNotEmpty) {
      return nameParts.first;
    }
    return 'Unknown Brand';
  }

  String get sizeName {
    // Extract size from product name (e.g. "6 kg", "13 kg")
    final regex = RegExp(r'(\d+)\s*kg');
    final match = regex.firstMatch(name);
    if (match != null) {
      return '${match.group(1)} kg';
    }
    return 'Unknown Size';
  }

  double get weightKg {
    // Extract weight from size name
    final regex = RegExp(r'(\d+)');
    final match = regex.firstMatch(sizeName);
    if (match != null) {
      return double.tryParse(match.group(1) ?? '0') ?? 0.0;
    }
    return 0.0;
  }

  Map<String, dynamic> toJson() {
    return {
      'product_id': id,
      'brand_id': brandId,
      'size_id': sizeId,
      'product_name': name,
      'product_image_url': imageUrl,
      'base_price': basePrice,
      'delivery_fee': deliveryFee,
      'stock_quantity': stockQuantity,
      'description': description,
      'is_available': isAvailable,
    };
  }

  // Convert to format expected by order creation
  Map<String, dynamic> toOrderFormat() {
    return {
      'product_id': id,
      'brand': brandName,
      'weight': sizeName,
      'price': basePrice,
      'delivery_fee': deliveryFee,
      'image_url': imageUrl,
    };
  }

  // Get total price including delivery
  double get totalPrice => basePrice + deliveryFee;

  // Check if product is in stock
  bool get isInStock => isAvailable && (stockQuantity == null || stockQuantity! > 0);
}