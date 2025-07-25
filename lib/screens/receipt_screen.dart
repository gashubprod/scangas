// ignore_for_file: unnecessary_import

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scangas_fresh/screens/order_history_screen.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'scan_screen.dart';

class ReceiptScreen extends StatefulWidget {
  final String gasType;
  final String gasWeight;
  final String gasImage;
  final double price;
  final double deliveryFee;
  final double total;
  final DateTime orderDate;

  const ReceiptScreen({
    Key? key,
    required this.gasType,
    required this.gasWeight,
    required this.gasImage,
    required this.price,
    required this.deliveryFee,
    required this.total,
    required this.orderDate,
  }) : super(key: key);

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final GlobalKey _receiptKey = GlobalKey();
  bool _isDownloading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE3F2FD),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Calculate available height for content
            final appBarHeight = 70.0;
            final availableHeight = constraints.maxHeight - appBarHeight;

            return Column(
              children: [
                // Custom App Bar - Fixed height
                SizedBox(
                  height: appBarHeight,
                  child: _buildCustomAppBar(),
                ),

                // Receipt Content - Uses remaining space
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: _buildResponsiveContent(availableHeight),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResponsiveContent(double availableHeight) {
    // Calculate minimum space needed for buttons
    // Reduced buttonSectionHeight as there are now two buttons instead of three
    const buttonSectionHeight = 100.0; // Adjusted for two buttons + padding
    final receiptMaxHeight =
        availableHeight - buttonSectionHeight - 32; // 32 for padding

    return Column(
      children: [
        const SizedBox(height: 16),

        // Receipt Card - Flexible height with constraints
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: receiptMaxHeight,
              minHeight: 300, // Minimum height to ensure readability
            ),
            child: RepaintBoundary(
              key: _receiptKey,
              child: _buildPremiumReceiptCard(),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Action Buttons - Fixed height
        SizedBox(
          height: buttonSectionHeight - 16, // Subtract padding
          child: _buildActionButtons(),
        ),

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCustomAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Color(0xFF1565C0),
                size: 20,
              ),
            ),
          ),
          const Expanded(
            child: Text(
              'Receipt',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1565C0),
              ),
            ),
          ),
          const SizedBox(width: 40), // Balance the layout
        ],
      ),
    );
  }

  Widget _buildPremiumReceiptCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Decorative top perforated edge
          _buildPerforatedEdge(isTop: true),

          // Receipt content - Flexible to fit available space
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: _buildReceiptContent(),
            ),
          ),

          // Decorative bottom perforated edge
          _buildPerforatedEdge(isTop: false),
        ],
      ),
    );
  }

  Widget _buildReceiptContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Adjust spacing based on available height
        final isCompact = constraints.maxHeight < 400;
        final spacing = isCompact ? 8.0 : 16.0;
        final smallSpacing = isCompact ? 6.0 : 12.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Receipt header
            _buildReceiptHeader(),

            SizedBox(height: spacing),

            // Product section
            _buildProductSection(isCompact),

            SizedBox(height: spacing),

            // Pricing breakdown
            _buildPricingSection(isCompact),

            SizedBox(height: smallSpacing),

            // Elegant divider
            _buildElegantDivider(),

            SizedBox(height: smallSpacing),

            // Total section
            _buildTotalSection(isCompact),

            SizedBox(height: spacing),

            // Date and order info
            _buildOrderInfo(isCompact),
          ],
        );
      },
    );
  }

  Widget _buildPerforatedEdge({required bool isTop}) {
    return Container(
      height: 16,
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: isTop
            ? const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              )
            : const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
      ),
      child: Row(
        children: List.generate(
          25,
          (index) => Expanded(
            child: Container(
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 0.5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: isTop
                    ? const BorderRadius.only(
                        bottomLeft: Radius.circular(8),
                        bottomRight: Radius.circular(8),
                      )
                    : const BorderRadius.only(
                        topLeft: Radius.circular(8),
                        topRight: Radius.circular(8),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptHeader() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF1565C0).withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF1565C0).withOpacity(0.2),
              width: 1,
            ),
          ),
          child: const Text(
            'RECEIPT',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
              color: Color(0xFF1565C0),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'ScanGas Fresh',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildProductSection(bool isCompact) {
    final imageSize = isCompact ? 50.0 : 60.0;
    final imageHeight = isCompact ? 60.0 : 75.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1565C0).withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Gas cylinder image with enhanced styling
          Container(
            width: imageSize,
            height: imageHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/progas_6kg.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return _buildPremiumGasIcon();
                },
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Product details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.gasType}',
                  style: TextStyle(
                    fontSize: isCompact ? 16 : 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1565C0),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.gasWeight,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1565C0),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingSection(bool isCompact) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildPriceRow(
            'Price', '${widget.price.toInt()} KES', false, isCompact),
        SizedBox(height: isCompact ? 8 : 10),
        _buildPriceRow(
          'Delivery',
          widget.deliveryFee == 0
              ? 'Free'
              : '${widget.deliveryFee.toInt()} KES',
          widget.deliveryFee == 0,
          isCompact,
        ),
      ],
    );
  }

  Widget _buildPriceRow(
      String label, String value, bool isHighlight, bool isCompact) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isCompact ? 14 : 16,
            fontWeight: FontWeight.w500,
            color: Colors.grey[700],
          ),
        ),
        Container(
          padding: isHighlight
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 4)
              : EdgeInsets.zero,
          decoration: isHighlight
              ? BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                )
              : null,
          child: Text(
            value,
            style: TextStyle(
              fontSize: isCompact ? 14 : 16,
              fontWeight: FontWeight.w600,
              color: isHighlight ? Colors.green[700] : const Color(0xFF1565C0),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildElegantDivider() {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            const Color(0xFF1565C0).withOpacity(0.3),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _buildTotalSection(bool isCompact) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1565C0).withOpacity(0.05),
            const Color(0xFF1565C0).withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1565C0).withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total',
            style: TextStyle(
              fontSize: isCompact ? 20 : 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1565C0),
            ),
          ),
          Text(
            '${widget.total.toInt()} KES',
            style: TextStyle(
              fontSize: isCompact ? 20 : 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1565C0),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderInfo(bool isCompact) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_today,
                size: 16,
                color: Colors.grey[600],
              ),
              const SizedBox(width: 8),
              Text(
                _formatDate(widget.orderDate),
                style: TextStyle(
                  fontSize: isCompact ? 12 : 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: isCompact ? 6 : 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle,
              size: 16,
              color: Colors.green[600],
            ),
            const SizedBox(width: 6),
            Text(
              'Order Completed',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.green[600],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Download Receipt Button
        Expanded(
          child: _buildPremiumButton(
            onPressed: _isDownloading ? null : _downloadReceipt,
            backgroundColor: const Color(0xFF1565C0),
            child: _isDownloading
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(width: 14),
                      Text(
                        'Downloading...',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.download_rounded,
                          color: Colors.white, size: 22),
                      SizedBox(width: 12),
                      Text(
                        'Download Receipt',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14), // Increased spacing between buttons
        // View Order History Button
        Expanded(
          child: _buildPremiumButton(
            onPressed: _navigateToOrderHistory,
            backgroundColor: const Color(0xFF455A64),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history_rounded, color: Colors.white, size: 22),
                SizedBox(width: 12),
                Text(
                  'View Order History',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPremiumButton({
    required VoidCallback? onPressed,
    required Color backgroundColor,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(
        minHeight: 48,
        maxHeight: 50,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: backgroundColor.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: child,
      ),
    );
  }

  Widget _buildPremiumGasIcon() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFF9800),
            Color(0xFFFFB74D),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1565C0), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Gas cylinder top handles
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
                3,
                (index) => Container(
                      width: 6,
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1565C0),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    )),
          ),
          const SizedBox(height: 8),
          // Gas cylinder body highlight
          Container(
            width: 30,
            height: 2,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.8),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${months[date.month]} ${date.day}, ${date.year}';
  }

  Future<void> _downloadReceipt() async {
    setState(() {
      _isDownloading = true;
    });

    try {
      // Request appropriate permissions based on platform
      bool hasPermission = await _requestStoragePermission();
      if (!hasPermission) {
        _showPremiumSnackBar('Storage permission required', isError: true);
        return;
      }

      // Capture the receipt as image
      RenderRepaintBoundary boundary = _receiptKey.currentContext!
          .findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      Uint8List pngBytes = byteData!.buffer.asUint8List();

      // Get the appropriate directory
      Directory? directory = await _getDownloadDirectory();

      if (directory != null) {
        // Create filename with timestamp
        String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
        String fileName = 'scangas_receipt_$timestamp.png';
        File file = File('${directory.path}/$fileName');

        // Write the file
        await file.writeAsBytes(pngBytes);

        _showPremiumSnackBar('Receipt downloaded successfully!');
      } else {
        _showPremiumSnackBar('Could not access storage', isError: true);
      }
    } catch (e) {
      _showPremiumSnackBar('Failed to download: ${e.toString()}',
          isError: true);
    } finally {
      setState(() {
        _isDownloading = false;
      });
    }
  }

  Future<bool> _requestStoragePermission() async {
    if (Platform.isAndroid) {
      final deviceInfoPlugin = DeviceInfoPlugin();
      final androidInfo = await deviceInfoPlugin.androidInfo;

      if (androidInfo.version.sdkInt >= 33) {
        // Android 13+ - Request specific media permissions
        var status = await Permission.photos.status;
        if (!status.isGranted) {
          status = await Permission.photos.request();
        }
        return status.isGranted;
      } else if (androidInfo.version.sdkInt >= 30) {
        // Android 11-12 - Use manage external storage or scoped storage
        var status = await Permission.manageExternalStorage.status;
        if (!status.isGranted) {
          status = await Permission.manageExternalStorage.request();
        }
        if (!status.isGranted) {
          // Fallback to regular storage permission
          status = await Permission.storage.request();
        }
        return status.isGranted;
      } else {
        // Android 10 and below
        return await Permission.storage.request().isGranted;
      }
    }
    return true; // iOS doesn't need explicit permission for app documents
  }

  Future<Directory?> _getDownloadDirectory() async {
    if (Platform.isAndroid) {
      // Try different approaches based on Android version
      try {
        // Try Downloads directory first
        final directory = Directory('/storage/emulated/0/Download');
        if (await directory.exists()) {
          return directory;
        }

        // Try Pictures directory
        final picturesDir = Directory('/storage/emulated/0/Pictures');
        if (await picturesDir.exists()) {
          final appDir = Directory('${picturesDir.path}/ScanGas');
          if (!await appDir.exists()) {
            await appDir.create(recursive: true);
          }
          return appDir;
        }

        // Fallback to external storage directory
        return await getExternalStorageDirectory();
      } catch (e) {
        // Final fallback to external storage
        return await getExternalStorageDirectory();
      }
    } else {
      // iOS - use documents directory
      return await getApplicationDocumentsDirectory();
    }
  }

  void _showPremiumSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? Colors.red[600] : const Color(0xFF1565C0),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _navigateToOrderHistory() {
    final Map<String, dynamic> newOrder = {
      'id':
          'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
      'brand': widget.gasType,
      'size': widget.gasWeight,
      'price': widget.price,
      'date':
          '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}',
      'status': 'Delivered',
      'location': 'Current Location',
    };

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderHistoryScreen(newOrder: newOrder),
      ),
    );
  }
}
