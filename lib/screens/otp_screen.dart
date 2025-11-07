import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

// Core imports
import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/validators.dart';
import '../core/utils/error_handler.dart';
import '../core/utils/intelligent_error_handler.dart';
import '../core/utils/snackbar_helper.dart';
import '../core/utils/responsive_helper.dart';
import '../core/services/auth_service.dart';
import '../core/services/api_service.dart';

// Widget imports
import '../core/widgets/mascot_widget.dart';
import '../core/widgets/premium_button.dart';
import '../core/widgets/premium_container.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> 
    with TickerProviderStateMixin {
  final List<FocusNode> _focusNodes = List.generate(AppConstants.otpLength, (_) => FocusNode());
  final List<TextEditingController> _controllers =
      List.generate(AppConstants.otpLength, (_) => TextEditingController());

  int _secondsRemaining = AppConstants.otpTimerDuration;
  bool _canResend = false;
  Timer? _timer;
  bool _isLoading = false;
  
  final AuthService _authService = AuthService();
  String? _phoneNumber;
  String? _userName;

  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _initializeAnimations();
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Get arguments passed from sign-up screen
    final arguments = ModalRoute.of(context)?.settings.arguments as Map<String, String>?;
    if (arguments != null) {
      _phoneNumber = arguments['phoneNumber'];
      _userName = arguments['userName'];
    }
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

  void _startTimer() {
    setState(() {
      _canResend = false;
      _secondsRemaining = AppConstants.otpTimerDuration;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_secondsRemaining > 0) {
            _secondsRemaining--;
          } else {
            _canResend = true;
            timer.cancel();
          }
        });
      }
    });
  }

  String get _enteredOtp =>
      _controllers.map((controller) => controller.text.trim()).join();

  String _getOtpInstructionText() {
    if (_phoneNumber == null || _phoneNumber!.isEmpty) {
      return 'Enter the 6-digit code sent to your phone';
    }
    
    // Format the phone number for display (0712 xxx 789 format)
    String displayNumber = _phoneNumber!;
    
    // Remove any existing formatting
    displayNumber = displayNumber.replaceAll(RegExp(r'[^0-9]'), '');
    
    // Ensure it's a Uganda number (starts with 07)
    if (displayNumber.length == 10 && displayNumber.startsWith('07')) {
      // Format as 0712 xxx 789 (show first 4 digits, mask middle, show last 3)
      final prefix = displayNumber.substring(0, 4); // 0712
      final suffix = displayNumber.substring(7); // 789
      displayNumber = '$prefix xxx $suffix';
    }
    
    return 'Enter the 6-digit code sent to\n$displayNumber';
  }

  Future<void> _verifyOtp() async {
    if (_isLoading) return;

    final otp = _enteredOtp;
    final validationError = Validators.validateOtp(otp);
    
    if (validationError != null) {
      HapticFeedback.lightImpact();
      IntelligentErrorHandler.handleError(
        context,
        validationError,
        errorContext: ErrorContext.otpVerification,
      );
      return;
    }

    if (_phoneNumber == null) {
      IntelligentErrorHandler.handleError(
        context,
        'Phone number not found',
        errorContext: ErrorContext.otpVerification,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _authService.verifyOtp(
        phoneNumber: _phoneNumber!,
        otpCode: otp,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (response.success) {
          HapticFeedback.mediumImpact();

          // 🔥 CRITICAL FIX: Store authentication tokens from successful OTP verification
          if (response.token != null && response.token!.isNotEmpty) {
            print('✅ Storing authentication token from OTP verification');
            final apiService = ApiService();
            await apiService.setAuthToken(response.token!);

            if (response.refreshToken != null && response.refreshToken!.isNotEmpty) {
              await apiService.setRefreshToken(response.refreshToken!);
              print('✅ Stored both access and refresh tokens successfully');
            }
          } else {
            print('⚠️ Warning: OTP verification successful but no token received');
          }

          // Show success message with psychology-friendly design
          SnackBarHelper.showCustom(
            context,
            '🎉 Welcome ${_userName ?? 'to ScanGas'}! Your account is now verified and ready to go!',
            backgroundColor: AppColors.universalSuccess,
            icon: Icons.celebration,
            duration: const Duration(seconds: 4),
          );

          // Navigate to home screen
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppConstants.homeRoute,
            (route) => false, // Remove all previous routes
          );
        } else {
          // Handle failed verification response
          IntelligentErrorHandler.handleError(
            context,
            response.message ?? 'Verification failed',
            errorContext: ErrorContext.otpVerification,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        // DEBUG: Print exact exception details at OTP screen level
        print('🚨 OTP SCREEN caught exception: $e');
        print('🚨 OTP SCREEN exception type: ${e.runtimeType}');
        if (e is ApiException) {
          print('🚨 OTP SCREEN ApiException statusCode: ${e.statusCode}');
          print('🚨 OTP SCREEN ApiException message: ${e.message}');
        }
        
        // Use intelligent error handler for all errors
        IntelligentErrorHandler.handleError(
          context,
          e,
          errorContext: ErrorContext.otpVerification,
          onRetry: () => _verifyOtp(),
        );
      }
    }
  }

  Future<void> _handleResendOtp() async {
    if (!_canResend || _phoneNumber == null || _userName == null) return;
    
    HapticFeedback.lightImpact();
    
    try {
      // Call register again to resend OTP
      final response = await _authService.register(
        name: _userName!,
        phoneNumber: _phoneNumber!,
      );
      
      if (response.success) {
        _startTimer();
        SnackBarHelper.showCustom(
          context,
          '📱 Fresh code sent to $_phoneNumber! Check your messages.',
          backgroundColor: AppColors.universalSuccess,
          icon: Icons.mark_email_read,
          duration: const Duration(seconds: 3),
        );
        
        // Clear current OTP input
        for (final controller in _controllers) {
          controller.clear();
        }
        _focusNodes.first.requestFocus();
      } else {
        // Handle failed resend response
        IntelligentErrorHandler.handleError(
          context,
          response.message ?? 'Failed to resend code',
          errorContext: ErrorContext.otpVerification,
        );
      }
    } catch (e) {
      // Use intelligent error handler for resend errors
      IntelligentErrorHandler.handleError(
        context,
        e,
        errorContext: ErrorContext.otpVerification,
        onRetry: () => _handleResendOtp(),
      );
    }
  }

  void _onChanged(String value, int index) {
    print('🔍 OTP Debug: Index $index, Value: "$value", Length: ${value.length}');
    if (value.isNotEmpty && index < AppConstants.otpLength - 1) {
      print('🔍 Moving focus from $index to ${index + 1}');
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      print('🔍 Moving focus back from $index to ${index - 1}');
      _focusNodes[index - 1].requestFocus();
    }
    
    // Auto-dismiss keyboard after entering the 6th digit
    if (index == AppConstants.otpLength - 1 && value.isNotEmpty) {
      // Check if all fields are filled
      bool allFieldsFilled = true;
      for (int i = 0; i < _controllers.length; i++) {
        if (_controllers[i].text.isEmpty) {
          allFieldsFilled = false;
          break;
        }
      }
      
      if (allFieldsFilled) {
        // Unfocus all text fields to dismiss keyboard
        for (final focusNode in _focusNodes) {
          focusNode.unfocus();
        }
        SystemChannels.textInput.invokeMethod('TextInput.hide');
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fadeController.dispose();
    _scaleController.dispose();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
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
          'Phone Verification',
          style: AppTypography.h2(context),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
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
                          child: MascotWidget.otp(
                            maxWidth: ResponsiveHelper.isSmallScreen(context) ? 140 : 160,
                            maxHeight: ResponsiveHelper.isSmallScreen(context) ? 140 : 160,
                          ),
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 16)),

                        // Title
                        Text(
                          'Verify Phone Number',
                          style: AppTypography.h1(context),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 8)),

                        // Subtitle - Dynamic phone number display
                        Text(
                          _getOtpInstructionText(),
                          style: AppTypography.bodyMedium(context).copyWith(
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 32, smallScreenSpacing: 24)),

                        // OTP Input Fields - Fixed overflow issue
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppConstants.defaultPadding * 0.5,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(AppConstants.otpLength, (index) {
                              final screenWidth = MediaQuery.of(context).size.width;
                              final availableWidth = screenWidth - (AppConstants.defaultPadding * 3);
                              final fieldSize = (availableWidth / AppConstants.otpLength).clamp(45.0, 55.0);
                              final bool isFocused = _focusNodes[index].hasFocus;
                              final bool hasText = _controllers[index].text.isNotEmpty;

                              return Flexible(
                                child: AnimatedContainer(
                                  duration: AppConstants.shortAnimationDuration,
                                  width: fieldSize,
                                  height: fieldSize,
                                  margin: EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                                    border: Border.all(
                                      color: isFocused
                                          ? AppColors.primary
                                          : hasText
                                              ? AppColors.primary.withOpacity(0.5)
                                              : AppColors.border,
                                      width: isFocused ? 2 : 1,
                                    ),
                                    boxShadow: [
                                      if (isFocused)
                                        BoxShadow(
                                          color: AppColors.primary.withOpacity(0.12),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        )
                                      else
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.04),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                    ],
                                  ),
                                  child: TextField(
                                    controller: _controllers[index],
                                    focusNode: _focusNodes[index],
                                    onChanged: (value) => _onChanged(value, index),
                                    maxLength: 1,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: AppTypography.h2(context).copyWith(
                                      letterSpacing: 0.5,
                                    ),
                                    decoration: const InputDecoration(
                                      counterText: '',
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),

                        const Spacer(),

                        // Resend Timer
                        GestureDetector(
                          onTap: _canResend ? _handleResendOtp : null,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 10),
                              horizontal: AppConstants.defaultPadding,
                            ),
                            decoration: BoxDecoration(
                              color: _canResend 
                                  ? AppColors.primary.withOpacity(0.1)
                                  : AppColors.transparent,
                              borderRadius: BorderRadius.circular(AppConstants.smallPadding),
                            ),
                            child: Text(
                              _canResend
                                  ? "Didn't receive code? Tap to resend"
                                  : "Resend in 00:${_secondsRemaining.toString().padLeft(2, '0')}",
                              style: AppTypography.caption(context).copyWith(
                                fontWeight: FontWeight.w600,
                                color: _canResend
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 16)),
                      ],
                    ),
                  ),
                ),

                // Verify button - Fixed at bottom
                Container(
                  margin: EdgeInsets.symmetric(
                    horizontal: AppConstants.defaultPadding,
                    vertical: AppConstants.defaultPadding,
                  ),
                  child: PremiumButton.primary(
                    text: 'VERIFY',
                    onPressed: _verifyOtp,
                    isLoading: _isLoading,
                    isEnabled: !_isLoading,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}