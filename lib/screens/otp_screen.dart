import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());

  int _secondsRemaining = 30;
  bool _canResend = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _canResend = false;
    _secondsRemaining = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_secondsRemaining > 0) {
          _secondsRemaining--;
        } else {
          _canResend = true;
          timer.cancel();
        }
      });
    });
  }

  String get _enteredOtp =>
      _controllers.map((controller) => controller.text.trim()).join();

  void _verifyOtp() {
    final otp = _enteredOtp;
    if (otp.length == 6) {
      debugPrint("Entered OTP: $otp");
      Navigator.pushNamed(context, '/scan');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Please enter all 6 digits",
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: Colors.red.shade400,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _onChanged(String value, int index) {
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    final screenSize = MediaQuery.of(context).size;
    final screenHeight = screenSize.height;
    final screenWidth = screenSize.width;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final availableHeight = screenHeight - keyboardHeight;
    
    // Dynamic sizing based on screen size
    final isSmallScreen = screenHeight < 700;
    final isVerySmallScreen = screenHeight < 600;
    final keyboardVisible = keyboardHeight > 0;
    
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: const Color(0xFFE8F4FD),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.08, // 8% of screen width
          ),
          child: Column(
            children: [
              // Top spacing - adaptive
              SizedBox(
                height: keyboardVisible 
                    ? availableHeight * 0.02 
                    : availableHeight * 0.05,
              ),
              
              // Mascot Image - flexible size
              if (!keyboardVisible || !isVerySmallScreen)
                Flexible(
                  flex: keyboardVisible ? 2 : 3,
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: keyboardVisible 
                          ? (isSmallScreen ? 80 : 100)
                          : (isSmallScreen ? 120 : 150),
                      maxWidth: screenWidth * 0.4,
                    ),
                    child: Image.asset(
                      'assets/otp_mascot.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              
              // Spacing after image
              SizedBox(
                height: keyboardVisible 
                    ? availableHeight * 0.02
                    : availableHeight * 0.03,
              ),
              
              // Title - iPhone style with original colors
              Text(
                "Verify Phone Number",
                style: GoogleFonts.inter(
                  fontSize: keyboardVisible 
                      ? (isSmallScreen ? 22 : 26)
                      : (isSmallScreen ? 26 : 32),
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3A8A), // Original blue
                  letterSpacing: -0.3,
                ),
                textAlign: TextAlign.center,
              ),
              
              // Small spacing
              SizedBox(height: availableHeight * 0.01),
              
              // Subtitle - iPhone style with original colors
              Text(
                "Enter the 6-digit code sent to +254 7xx xxx xxx",
                style: GoogleFonts.inter(
                  fontSize: keyboardVisible ? 14 : 16,
                  color: const Color(0xFF64748B), // Original gray
                  height: 1.3,
                  fontWeight: FontWeight.w400,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              
              // Main content spacing
              SizedBox(
                height: keyboardVisible 
                    ? availableHeight * 0.03
                    : availableHeight * 0.05,
              ),
              
              // OTP Input Fields - iPhone style with original colors
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(6, (index) {
                  final fieldSize = (screenWidth - 80) / 8; // Account for padding and spacing
                  final finalFieldSize = fieldSize.clamp(
                    keyboardVisible ? 35.0 : 40.0, // Min size
                    keyboardVisible ? 45.0 : 55.0, // Max size
                  );
                  
                  final bool isFocused = _focusNodes[index].hasFocus;
                  final bool hasText = _controllers[index].text.isNotEmpty;
                  
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: finalFieldSize,
                    height: keyboardVisible ? 45 : 56,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14), // iPhone-like rounded corners
                      border: Border.all(
                        color: isFocused
                            ? const Color(0xFF1E3A8A) // Original blue
                            : hasText 
                                ? const Color(0xFF1E3A8A) // Original blue for filled
                                : const Color(0xFFE2E8F0), // Original light gray border
                        width: isFocused ? 2 : 1.5,
                      ),
                      boxShadow: [
                        if (isFocused)
                          BoxShadow(
                            color: const Color(0xFF1E3A8A).withOpacity(0.15),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        else
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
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
                      style: GoogleFonts.inter(
                        fontSize: keyboardVisible ? 20 : 24,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E3A8A), // Original text color
                        letterSpacing: 0.5,
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  );
                }),
              ),
              
              // Spacer to push bottom content
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(height: availableHeight * 0.03),
                    
                        // Resend Timer - iPhone style with original colors
                        GestureDetector(
                          onTap: _canResend ? _startTimer : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                            child: Text(
                              _canResend
                                  ? "Didn't receive code? Tap to resend"
                                  : "Resend in 00:${_secondsRemaining.toString().padLeft(2, '0')}",
                              style: GoogleFonts.inter(
                                fontSize: keyboardVisible ? 13 : 15,
                                fontWeight: FontWeight.w500,
                                color: _canResend 
                                    ? const Color(0xFFFF6B35) // Original orange
                                    : const Color(0xFF64748B), // Original gray
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              
              // Verify Button - iPhone style with original colors
              Container(
                width: double.infinity,
                height: keyboardVisible ? 50 : 56,
                margin: EdgeInsets.only(
                  bottom: keyboardVisible ? 8 : 16,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16), // iPhone button radius
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFFF6B35), // Original orange
                      Color(0xFFFF8A50), // Original lighter orange
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6B35).withOpacity(0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    "VERIFY",
                    style: GoogleFonts.inter(
                      fontSize: keyboardVisible ? 16 : 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}