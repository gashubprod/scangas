import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Core imports
import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/validators.dart';
import '../core/utils/snackbar_helper.dart';
import '../core/utils/responsive_helper.dart';
import '../core/services/auth_service.dart';
import '../core/services/api_service.dart';

// Widget imports
import '../core/widgets/mascot_widget.dart';
import '../core/widgets/premium_button.dart';
import '../core/widgets/premium_text_field.dart';
import '../core/widgets/premium_container.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> 
    with TickerProviderStateMixin {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final FocusNode _nameFocusNode;
  late final FocusNode _phoneFocusNode;
  late final GlobalKey<FormState> _formKey;

  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  String? _nameError;
  String? _phoneError;
  bool _isLoading = false;
  
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initializeAnimations();
  }

  void _initializeControllers() {
    _nameController = TextEditingController();
    _phoneController = TextEditingController(text: '07'); // Start with "07"
    _nameFocusNode = FocusNode();
    _phoneFocusNode = FocusNode();
    _formKey = GlobalKey<FormState>();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: AppConstants.longAnimationDuration,
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    _fadeController.forward();
    _scaleController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _nameFocusNode.dispose();
    _phoneFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleContinue() async {
    if (_isLoading) return;

    setState(() {
      _nameError = Validators.validateName(_nameController.text);
      _phoneError = Validators.validatePhone(_phoneController.text);
    });

    if (_nameError != null || _phoneError != null) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _authService.register(
        name: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim().replaceAll(' ', ''), // Remove spaces for API
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (response.success) {
          HapticFeedback.mediumImpact();

          // Store phone number for silent re-authentication
          final cleanPhone = _phoneController.text.trim().replaceAll(' ', '');
          await _authService.storePhoneNumber(cleanPhone, name: _nameController.text.trim());

          // Show success message if OTP was sent
          if (response.otpSent != null) {
            SnackBarHelper.showSuccess(
              context,
              'OTP sent to ${_phoneController.text}',
            );
          }

          // Navigate to OTP screen with phone number
          Navigator.pushNamed(
            context, 
            AppConstants.otpRoute,
            arguments: {
              'phoneNumber': _phoneController.text.trim().replaceAll(' ', ''), // Clean format for OTP
              'userName': _nameController.text.trim(),
            },
          );
        } else {
          SnackBarHelper.showError(
            context, 
            response.message ?? 'Registration failed. Please try again.',
          );
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        SnackBarHelper.showError(context, e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        SnackBarHelper.showError(
          context, 
          'Something went wrong. Please try again.',
        );
      }
    }
  }

  void _handleNameChanged(String value) {
    if (_nameError != null) {
      setState(() {
        _nameError = null;
      });
    }
  }

  void _handlePhoneChanged(String value) {
    if (_phoneError != null) {
      setState(() {
        _phoneError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: AppColors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Welcome to ${AppConstants.appName}',
          style: AppTypography.h2(context),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // Main content container
                  Expanded(
                    child: PremiumContainer.main(
                      child: Column(
                        children: [
                          // Mascot section
                          Flexible(
                            flex: 3,
                            child: MascotWidget.signUp(
                              maxWidth: ResponsiveHelper.isSmallScreen(context) ? 150 : 180,
                              maxHeight: ResponsiveHelper.isSmallScreen(context) ? 150 : 180,
                            ),
                          ),

                          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 24, smallScreenSpacing: 16)),

                          // Title
                          Text(
                            'Get Started',
                            style: AppTypography.h1(context),
                            textAlign: TextAlign.center,
                          ),

                          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 32, smallScreenSpacing: 24)),

                          // Name input field
                          PremiumTextField.name(
                            controller: _nameController,
                            errorText: _nameError,
                            onChanged: _handleNameChanged,
                            focusNode: _nameFocusNode,
                          ),

                          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 16, smallScreenSpacing: 12)),

                          // Phone input field
                          PremiumTextField.phone(
                            controller: _phoneController,
                            errorText: _phoneError,
                            onChanged: _handlePhoneChanged,
                            focusNode: _phoneFocusNode,
                          ),

                          const Spacer(),

                          // Terms text
                          Text(
                            AppConstants.termsMessage,
                            textAlign: TextAlign.center,
                            style: AppTypography.caption(context).copyWith(
                              height: 1.4,
                            ),
                          ),

                          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 16)),
                        ],
                      ),
                    ),
                  ),

                  // Continue button - Fixed at bottom
                  Container(
                    margin: EdgeInsets.symmetric(
                      horizontal: AppConstants.defaultPadding,
                      vertical: AppConstants.defaultPadding,
                    ),
                    child: PremiumButton.primary(
                      text: 'Continue',
                      onPressed: _handleContinue,
                      isLoading: _isLoading,
                      isEnabled: !_isLoading,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
