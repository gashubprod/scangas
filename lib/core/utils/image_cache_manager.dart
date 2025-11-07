import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Advanced image caching manager for ScanGas cylinder images
class ScanGasImageCache {
  static final ScanGasImageCache _instance = ScanGasImageCache._internal();
  factory ScanGasImageCache() => _instance;
  ScanGasImageCache._internal();

  /// Custom cache manager for cylinder images with optimized settings
  static final cylinderImageCache = CacheManager(
    Config(
      'scangas_cylinder_images',
      stalePeriod: const Duration(days: 7), // Images rarely change
      maxNrOfCacheObjects: 100, // Store up to 100 images
      repo: JsonCacheInfoRepository(databaseName: 'scangas_images.db'),
      fileService: HttpFileService(),
    ),
  );

  /// Preload critical cylinder images for better performance
  static Future<void> preloadCriticalImages() async {
    final criticalImages = [
      'progas_6kg.jpg',
      'progas_13kg.jpg',
      'total_gas_6kg.jpg',
      'total_gas_13kg.jpg',
      'k_gas_6kg.jpg',
      'k_gas_13kg.jpg',
    ];

    for (final image in criticalImages) {
      try {
        await cylinderImageCache.downloadFile(
          'http://CDN_IP_PLACEHOLDER/cylinders/$image',
        );
      } catch (e) {
        debugPrint('Failed to preload image: $image');
      }
    }
  }

  /// Get optimized cylinder image widget with caching and error handling
  static Widget getCylinderImage({
    required String? imageUrl,
    required double width,
    required double height,
    BoxFit fit = BoxFit.contain,
    String? brandName,
    String? size,
  }) {
    // Return placeholder if no URL provided
    if (imageUrl == null || imageUrl.isEmpty) {
      return _buildPlaceholder(width, height, brandName, size);
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      cacheManager: cylinderImageCache,
      width: width,
      height: height,
      fit: fit,
      placeholder: (context, url) => _buildLoadingPlaceholder(width, height),
      errorWidget: (context, url, error) {
        debugPrint('Failed to load cylinder image: $url, Error: $error');
        return _buildErrorPlaceholder(width, height, brandName, size);
      },
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 100),
      // Additional optimization
      memCacheWidth: (width * 2).round(), // 2x for high DPI screens
      memCacheHeight: (height * 2).round(),
    );
  }

  /// Build placeholder widget for missing images
  static Widget _buildPlaceholder(double width, double height, String? brandName, String? size) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.propane_tank_outlined,
            size: height * 0.4,
            color: const Color(0xFF00AE04).withOpacity(0.7),
          ),
          if (brandName != null) ...[
            const SizedBox(height: 4),
            Text(
              brandName,
              style: TextStyle(
                fontSize: height * 0.08,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF333333),
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (size != null) ...[
            Text(
              size,
              style: TextStyle(
                fontSize: height * 0.07,
                color: const Color(0xFF666666),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  /// Build loading placeholder with shimmer effect
  static Widget _buildLoadingPlaceholder(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFF8FAFC),
      ),
      child: Center(
        child: SizedBox(
          width: width * 0.3,
          height: width * 0.3,
          child: const CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00AE04)),
          ),
        ),
      ),
    );
  }

  /// Build error placeholder with retry option
  static Widget _buildErrorPlaceholder(double width, double height, String? brandName, String? size) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFECACA),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: height * 0.3,
            color: const Color(0xFFEF4444).withOpacity(0.7),
          ),
          const SizedBox(height: 4),
          Text(
            'Image not\navailable',
            style: TextStyle(
              fontSize: height * 0.07,
              color: const Color(0xFFEF4444),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          if (brandName != null) ...[
            const SizedBox(height: 2),
            Text(
              brandName,
              style: TextStyle(
                fontSize: height * 0.06,
                color: const Color(0xFF666666),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  /// Clear image cache (useful for debugging or storage management)
  static Future<void> clearCache() async {
    await cylinderImageCache.emptyCache();
  }

  /// Get cache size information
  static Future<Map<String, dynamic>> getCacheInfo() async {
    final cacheKeys = await cylinderImageCache.store.getAllObjects();
    final totalFiles = cacheKeys.length;
    
    int totalSize = 0;
    for (final key in cacheKeys) {
      final file = await cylinderImageCache.store.getFile(key.key);
      if (file != null && await file.exists()) {
        totalSize += await file.length();
      }
    }

    return {
      'totalFiles': totalFiles,
      'totalSizeBytes': totalSize,
      'totalSizeMB': (totalSize / (1024 * 1024)).toStringAsFixed(2),
    };
  }
}

/// Extension for easy integration with Product model
extension ProductImageExtension on Object {
  Widget getCylinderImageWidget({
    required double width,
    required double height,
    BoxFit fit = BoxFit.contain,
  }) {
    // This would be implemented based on your Product model structure
    // For now, returning a placeholder
    return ScanGasImageCache.getCylinderImage(
      imageUrl: null, // Replace with actual product image URL
      width: width,
      height: height,
      fit: fit,
      brandName: 'Brand', // Replace with actual brand name
      size: 'Size', // Replace with actual size
    );
  }
}