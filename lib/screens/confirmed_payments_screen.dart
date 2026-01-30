import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'receipt_screen.dart';
import 'scan_screen.dart';

class PaymentConfirmationScreen extends StatefulWidget {
  final String cylinderImage;
  final String cylinderSize;
  final double price;
  final double deliveryFee;
  final String? paymentId; // Payment ID for receipt lookup

  const PaymentConfirmationScreen({
    Key? key,
    this.cylinderImage = '',
    this.cylinderSize = '',
    this.price = 0.0,
    this.deliveryFee = 0.0,
    this.paymentId,
  }) : super(key: key);

  @override
  State<PaymentConfirmationScreen> createState() =>
      _PaymentConfirmationScreenState();
}

class _PaymentConfirmationScreenState extends State<PaymentConfirmationScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  // Your exact color scheme maintained
  static const Color _backgroundColor = Color(0xFFEDF4EC);
  static const Color _headingColor = Color(0xFF333333);
  static const Color _highlightColor = Color(0xFF00AE04);
  static const Color _labelColor = Color(0xFF666666);
  static const String _fontFamilyDisplay = 'SF Pro Display';
  static const String _fontFamilyText = 'SF Pro Text';

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startAnimations();
    HapticFeedback.lightImpact();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.7,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
  }

  void _startAnimations() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _fadeController.forward();
    });

    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _scaleController.forward();
    });

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _slideController.forward();
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _navigateToReceipt() {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReceiptScreen(
          paymentId: widget.paymentId, // Fetch receipt by payment ID
          gasType: 'ProGas',
          gasWeight: widget.cylinderSize,
          gasImage: widget.cylinderImage,
          price: widget.price,
          deliveryFee: widget.deliveryFee,
          total: widget.price + widget.deliveryFee,
          orderDate: DateTime.now(),
        ),
      ),
    );
  }

  void _navigateToHome() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final safeAreaHeight = screenHeight -
        MediaQuery.of(context).padding.top -
        MediaQuery.of(context).padding.bottom;
    final scaleFactor = (safeAreaHeight / 800).clamp(0.75, 1.1);

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _fadeAnimation,
          builder: (context, child) {
            return Opacity(
              opacity: _fadeAnimation.value,
              child: child, // Use the child argument here
            );
          },
          child: Padding(
            // This Padding becomes the child
            padding: EdgeInsets.symmetric(horizontal: 36.0 * scaleFactor),
            child: Column(
              children: [
                SizedBox(height: 60 * scaleFactor),
                _buildPaymentConfirmedTitle(scaleFactor),
                SizedBox(height: 64 * scaleFactor),
                _buildMascotImage(scaleFactor),
                SizedBox(height: 56 * scaleFactor),
                _buildThankYouText(scaleFactor),
                SizedBox(height: 20 * scaleFactor),
                _buildCustomMessage(scaleFactor),
                SizedBox(height: 12 * scaleFactor),
                _buildEncouragementText(scaleFactor),
                const Spacer(),
                SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    children: [
                      _buildViewReceiptButton(scaleFactor),
                      SizedBox(height: 16 * scaleFactor),
                      _buildContinueButton(scaleFactor),
                      SizedBox(height: 48 * scaleFactor),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentConfirmedTitle(double scaleFactor) {
    return Text(
      'Payment Confirmed',
      style: TextStyle(
        fontSize: (32 * scaleFactor).clamp(24.0, 36.0),
        fontWeight: FontWeight.w700,
        color: _headingColor,
        letterSpacing: -1.2,
        height: 1.05,
        fontFamily: _fontFamilyDisplay,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildMascotImage(double scaleFactor) {
    final imageSize = (200 * scaleFactor).clamp(140.0, 220.0);

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            width: imageSize,
            height: imageSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFFBFCFD),
                  Color(0xFFF6F8FB),
                ],
                stops: [0.0, 0.5, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 60,
                  offset: const Offset(0, 30),
                  spreadRadius: -8,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                  spreadRadius: -4,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.8),
                width: 0.5,
              ),
            ),
            padding: EdgeInsets.all(24 * scaleFactor),
            child: Image.asset(
              'assets/payments_mascot.png',
              fit: BoxFit.contain,
            ),
          ),
        );
      },
    );
  }

  Widget _buildThankYouText(double scaleFactor) {
    return Text(
      'Thank you!',
      style: TextStyle(
        fontSize: (42 * scaleFactor).clamp(30.0, 46.0),
        fontWeight: FontWeight.w800,
        color: _highlightColor,
        letterSpacing: -1.5,
        height: 1.0,
        fontFamily: _fontFamilyDisplay,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildCustomMessage(double scaleFactor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12 * scaleFactor),
      child: Text(
        'As the flame lights up, may your cooking shine.',
        style: TextStyle(
          fontSize: (18 * scaleFactor).clamp(15.0, 20.0),
          color: _headingColor.withOpacity(0.85),
          height: 1.4,
          letterSpacing: -0.3,
          fontWeight: FontWeight.w500,
          fontFamily: _fontFamilyText,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildEncouragementText(double scaleFactor) {
    return Text(
      'Keep up the great work',
      style: TextStyle(
        fontSize: (16 * scaleFactor).clamp(13.0, 17.0),
        color: _labelColor.withOpacity(0.8),
        fontWeight: FontWeight.w500,
        letterSpacing: -0.2,
        height: 1.3,
        fontFamily: _fontFamilyText,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildViewReceiptButton(double scaleFactor) {
    return Container(
      width: double.infinity,
      height: (54 * scaleFactor).clamp(48.0, 58.0),
      margin: EdgeInsets.symmetric(horizontal: 8 * scaleFactor),
      child: ElevatedButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          Future.delayed(const Duration(milliseconds: 150), () {
            _navigateToReceipt();
          });
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: _headingColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
          splashFactory: InkRipple.splashFactory,
        ).copyWith(
          overlayColor:
              MaterialStateProperty.all(Colors.white.withOpacity(0.1)),
        ),
        child: Text(
          'View Receipt',
          style: TextStyle(
            fontSize: (16 * scaleFactor).clamp(14.0, 17.0),
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            fontFamily: _fontFamilyText,
          ),
        ),
      ),
    );
  }

  Widget _buildContinueButton(double scaleFactor) {
    return Container(
      width: double.infinity,
      height: (56 * scaleFactor).clamp(50.0, 60.0),
      margin: EdgeInsets.symmetric(horizontal: 8 * scaleFactor),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _highlightColor,
            _highlightColor.withOpacity(0.9),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: _highlightColor.withOpacity(0.4),
            blurRadius: 24,
            offset: const Offset(0, 12),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: _highlightColor.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          Future.delayed(const Duration(milliseconds: 150), () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => const ScanScreen()),
              (route) => false,
            );
          });
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          splashFactory: InkRipple.splashFactory,
        ).copyWith(
          overlayColor:
              MaterialStateProperty.all(Colors.white.withOpacity(0.15)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.home_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              'Home',
              style: TextStyle(
                fontSize: (17 * scaleFactor).clamp(15.0, 19.0),
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                fontFamily: _fontFamilyText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
