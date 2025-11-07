import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_theme.dart';

/// Specialized OTP input field widget with enhanced styling and behavior
class OtpInputField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final int index;
  final bool isLastField;
  
  const OtpInputField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.index,
    this.isLastField = false,
  });
  
  @override
  State<OtpInputField> createState() => _OtpInputFieldState();
}

class _OtpInputFieldState extends State<OtpInputField> 
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  bool _hasFocus = false;
  bool _hasText = false;
  
  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: AppConstants.shortAnimationDuration,
      vsync: this,
    );
    
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
    
    widget.focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }
  
  @override
  void dispose() {
    _animationController.dispose();
    widget.focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    super.dispose();
  }
  
  void _handleFocusChange() {
    setState(() {
      _hasFocus = widget.focusNode.hasFocus;
    });
    
    if (_hasFocus) {
      _animationController.forward();
    } else {
      _animationController.reverse();
    }
  }
  
  void _handleTextChange() {
    final newHasText = widget.controller.text.isNotEmpty;
    if (_hasText != newHasText) {
      setState(() {
        _hasText = newHasText;
      });
    }
  }
  
  double _getFieldSize(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    return screenHeight > AppConstants.smallScreenHeight ? 52.0 : 48.0;
  }
  
  Color _getBorderColor() {
    if (_hasFocus) return AppColors.borderFocused;
    if (_hasText) return AppColors.primary.withOpacity(0.5);
    return AppColors.border;
  }
  
  double _getBorderWidth() {
    return _hasFocus ? 2.0 : 1.0;
  }
  
  List<BoxShadow> _getBoxShadow() {
    if (_hasFocus) {
      return [
        BoxShadow(
          color: AppColors.primary.withOpacity(0.12),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];
    }
    return AppTheme.lightShadow;
  }
  
  @override
  Widget build(BuildContext context) {
    final fieldSize = _getFieldSize(context);
    
    return ScaleTransition(
      scale: _scaleAnimation,
      child: AnimatedContainer(
        duration: AppConstants.shortAnimationDuration,
        width: fieldSize,
        height: fieldSize,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
          border: Border.all(
            color: _getBorderColor(),
            width: _getBorderWidth(),
          ),
          boxShadow: _getBoxShadow(),
        ),
        child: TextField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          onChanged: (value) {
            // Add haptic feedback for better UX
            if (value.isNotEmpty) {
              HapticFeedback.selectionClick();
            }
            widget.onChanged(value);
          },
          maxLength: 1,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          style: AppTypography.h3(context).copyWith(
            fontWeight: FontWeight.w700,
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
  }
}

/// Complete OTP input widget that manages multiple fields
class OtpInputWidget extends StatefulWidget {
  final int length;
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  
  const OtpInputWidget({
    super.key,
    this.length = AppConstants.otpLength,
    required this.onCompleted,
    this.onChanged,
  });
  
  @override
  State<OtpInputWidget> createState() => _OtpInputWidgetState();
}

class _OtpInputWidgetState extends State<OtpInputWidget> {
  late List<TextEditingController> _controllers;
  late List<FocusNode> _focusNodes;
  
  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (_) => FocusNode());
    
    for (int i = 0; i < widget.length; i++) {
      _controllers[i].addListener(() => _handleTextChange(i));
    }
  }
  
  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }
  
  void _handleTextChange(int index) {
    final text = _controllers[index].text;
    
    if (text.isNotEmpty && index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (text.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    
    _notifyChanges();
  }
  
  void _notifyChanges() {
    final otp = _controllers.map((c) => c.text.trim()).join();
    widget.onChanged?.call(otp);
    
    if (otp.length == widget.length) {
      widget.onCompleted(otp);
    }
  }
  
  void clear() {
    for (final controller in _controllers) {
      controller.clear();
    }
    _focusNodes.first.requestFocus();
  }
  
  String get value => _controllers.map((c) => c.text.trim()).join();
  
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(widget.length, (index) {
        return OtpInputField(
          controller: _controllers[index],
          focusNode: _focusNodes[index],
          onChanged: (value) => _handleTextChange(index),
          index: index,
          isLastField: index == widget.length - 1,
        );
      }),
    );
  }
}