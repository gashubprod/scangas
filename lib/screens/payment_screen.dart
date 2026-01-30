import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'confirmed_payments_screen.dart';
import '../core/services/api_service.dart';
import '../core/config/api_config.dart';
import 'receipt_screen.dart';

class ConfirmPaymentScreen extends StatefulWidget {
  final String cylinderImage;
  final String cylinderSize;
  final double price;
  final double deliveryFee;
  final String? orderId;
  final String? customerId;
  final String? vendorId;
  final String? gasType;

  const ConfirmPaymentScreen({
    Key? key,
    required this.cylinderImage,
    required this.cylinderSize,
    required this.price,
    required this.deliveryFee,
    this.orderId,
    this.customerId,
    this.vendorId,
    this.gasType,
  }) : super(key: key);

  @override
  State<ConfirmPaymentScreen> createState() => _ConfirmPaymentScreenState();
}

class _ConfirmPaymentScreenState extends State<ConfirmPaymentScreen> {
  String selectedPaymentMethod = 'Cash'; // Default to Cash
  bool _isProcessing = false;
  final ApiService _apiService = ApiService();

  @override
  Widget build(BuildContext context) {
    double totalAmount = widget.price + widget.deliveryFee;

    return Scaffold(
      backgroundColor: const Color(0xFFB5D6D3),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Center(
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 400),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F6F2),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title
                    const Text(
                      'Confirm Payment',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Cylinder Image
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/progas_6kg.png',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF2C3E50),
                                  width: 2.5,
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned(
                                    top: 6,
                                    child: Container(
                                      width: 24,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF3498DB),
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                          color: const Color(0xFF2C3E50),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.face,
                                    size: 32,
                                    color: Color(0xFF2C3E50),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Order Details
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.black.withOpacity(0.05),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                              'Cylinder Size:', widget.cylinderSize),
                          const SizedBox(height: 8),
                          _buildDetailRow('Price:',
                              'Ksh ${widget.price.toStringAsFixed(0)}'),
                          const SizedBox(height: 8),
                          _buildDetailRow('Delivery Fee:', 'FREE'),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            height: 1,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.grey.withOpacity(0.3),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailRow(
                            'Total:',
                            'Ksh ${widget.price.toStringAsFixed(0)}',
                            isTotal: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Payment Method Section
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Choose Payment Method',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2C3E50),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // M-Pesa Option
                    _buildPaymentOption(
                      'M-Pesa',
                      Icons.phone_android,
                      isSelected: selectedPaymentMethod == 'M-Pesa',
                      onTap: () {
                        setState(() {
                          selectedPaymentMethod = 'M-Pesa';
                        });
                      },
                    ),
                    const SizedBox(height: 10),

                    // Cash on Delivery Option
                    _buildPaymentOption(
                      'Cash on Delivery',
                      Icons.money,
                      isSelected: selectedPaymentMethod == 'Cash on Delivery',
                      onTap: () {
                        setState(() {
                          selectedPaymentMethod = 'Cash on Delivery';
                        });
                      },
                    ),
                    const SizedBox(height: 24),

                    // Confirm Button
                    Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF27AE60).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _isProcessing ? null : _processPayment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF27AE60),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _isProcessing
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text(
                                'Confirm & Pay',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? 16 : 14,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
            color: const Color(0xFF2C3E50),
            letterSpacing: -0.2,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? 16 : 14,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
            color: isTotal ? const Color(0xFF27AE60) : const Color(0xFF2C3E50),
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentOption(String title, IconData icon,
      {required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF27AE60)
                : Colors.grey.withOpacity(0.2),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0xFF27AE60).withOpacity(0.1)
                  : Colors.black.withOpacity(0.03),
              blurRadius: isSelected ? 8 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF27AE60).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: const Color(0xFF27AE60),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                  letterSpacing: -0.2,
                ),
              ),
            ),
            AnimatedScale(
              scale: isSelected ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Color(0xFF27AE60),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Process payment via Payment Service API
  Future<void> _processPayment() async {
    setState(() {
      _isProcessing = true;
    });

    try {
      await _apiService.initialize();

      // Calculate total amount in cents (KES)
      final totalAmount = ((widget.price + widget.deliveryFee) * 100).toInt();

      // Validate required fields
      if (widget.orderId == null || widget.orderId!.isEmpty) {
        throw Exception('Order ID is required');
      }
      if (widget.customerId == null || widget.customerId!.isEmpty) {
        throw Exception('Customer ID is required');
      }

      // Prepare payment request
      final paymentData = {
        'order_id': widget.orderId,
        'customer_id': widget.customerId,
        'shop_owner_id': widget.vendorId ?? '00000000-0000-0000-0000-000000000001',
        'amount': totalAmount,
        'currency': 'KES',
        'mode': selectedPaymentMethod == 'M-Pesa' ? 'stk' : 'cash',
      };

      // Add phone number for M-Pesa STK
      if (selectedPaymentMethod == 'M-Pesa') {
        // TODO: Get actual user phone number
        paymentData['phone_number'] = '+254795559545'; // Temporary
      }

      print('💳 Creating payment: $paymentData');

      // Create payment
      final response = await http.post(
        Uri.parse('${ApiConfig.paymentServiceUrl}/api/v1/payments'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${_apiService.authToken}',
        },
        body: json.encode(paymentData),
      );

      print('💳 Payment response: ${response.statusCode}');
      print('💳 Payment body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        final paymentResponse = json.decode(response.body);
        final paymentId = paymentResponse['payment_id'];

        print('✅ Payment created: $paymentId');

        if (selectedPaymentMethod == 'Cash') {
          // For cash: show message that driver will collect
          _showPaymentSuccess(paymentId, isStk: false);
        } else {
          // For M-Pesa: STK push initiated
          _showPaymentSuccess(paymentId, isStk: true);
        }
      } else {
        throw Exception('Failed to create payment: ${response.body}');
      }
    } catch (e) {
      print('❌ Payment error: $e');
      _showPaymentError(e.toString());
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showPaymentSuccess(String paymentId, {required bool isStk}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF27AE60), size: 28),
              SizedBox(width: 12),
              Text(
                'Payment Initiated',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2C3E50),
                ),
              ),
            ],
          ),
          content: Text(
            isStk
                ? 'M-Pesa STK Push sent to your phone.\n\nPlease enter your PIN to complete the payment.'
                : 'Cash payment confirmed!\n\nThe driver will collect KES ${(widget.price + widget.deliveryFee).toStringAsFixed(0)} upon delivery.\n\nYour receipt will be available after the driver confirms collection.',
            style: const TextStyle(
              color: Color(0xFF2C3E50),
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                // Navigate to payment confirmation screen with payment ID
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (context) => PaymentConfirmationScreen(
                      cylinderImage: widget.cylinderImage,
                      cylinderSize: widget.cylinderSize,
                      price: widget.price,
                      deliveryFee: widget.deliveryFee,
                      paymentId: paymentId, // Pass payment ID for receipt lookup
                    ),
                  ),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF27AE60),
              ),
              child: const Text(
                'OK',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showPaymentError(String error) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 28),
              SizedBox(width: 12),
              Text(
                'Payment Failed',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2C3E50),
                ),
              ),
            ],
          ),
          content: Text(
            'Failed to process payment.\n\nError: $error',
            style: const TextStyle(
              color: Color(0xFF2C3E50),
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }
}
