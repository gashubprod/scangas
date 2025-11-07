import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_theme.dart';

/// Custom phone formatter for Uganda numbers starting with 07X
class UgandaPhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    
    // Remove all non-digit characters
    final digitsOnly = text.replaceAll(RegExp(r'[^\d]'), '');
    
    // If user tries to delete the "07" prefix, prevent it
    if (digitsOnly.length < 2 && oldValue.text.startsWith('07')) {
      return TextEditingValue(
        text: '07',
        selection: TextSelection.collapsed(offset: 2),
      );
    }
    
    // Ensure it starts with "07"
    String formatted;
    if (digitsOnly.isEmpty) {
      formatted = '07';
    } else if (!digitsOnly.startsWith('07')) {
      // If user tries to input different start, force it to start with 07
      if (digitsOnly.length == 1 && digitsOnly != '0') {
        formatted = '07$digitsOnly';
      } else {
        formatted = '07${digitsOnly.substring(digitsOnly.startsWith('0') ? 1 : 0)}';
      }
    } else {
      formatted = digitsOnly;
    }
    
    // Limit to 10 digits total (07XXXXXXXX)
    if (formatted.length > 10) {
      formatted = formatted.substring(0, 10);
    }
    
    // Format as "07X XXX XXXX" when appropriate
    if (formatted.length > 6) {
      formatted = '${formatted.substring(0, 3)} ${formatted.substring(3, 6)} ${formatted.substring(6)}';
    } else if (formatted.length > 3) {
      formatted = '${formatted.substring(0, 3)} ${formatted.substring(3)}';
    }
    
    // Auto-dismiss keyboard when 10 digits are entered (formatted as "07X XXX XXXX")
    if (formatted.replaceAll(' ', '').length == 10) {
      SystemChannels.textInput.invokeMethod('TextInput.hide');
    }
    
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Premium text field widget with consistent styling and behavior
class PremiumTextField extends StatefulWidget {
  final TextEditingController? controller;
  final String? hintText;
  final String? labelText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final int maxLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final String? Function(String?)? validator;
  final FocusNode? focusNode;
  final EdgeInsets? contentPadding;
  final double? height;
  
  const PremiumTextField({
    super.key,
    this.controller,
    this.hintText,
    this.labelText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.maxLines = 1,
    this.maxLength,
    this.inputFormatters,
    this.onChanged,
    this.onTap,
    this.validator,
    this.focusNode,
    this.contentPadding,
    this.height,
  });
  
  /// Factory constructor for name input
  factory PremiumTextField.name({
    TextEditingController? controller,
    String? hintText,
    String? errorText,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    FocusNode? focusNode,
  }) {
    return PremiumTextField(
      controller: controller,
      hintText: hintText ?? 'Nickname',
      errorText: errorText,
      prefixIcon: Icons.person_outline_rounded,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      onChanged: onChanged,
      validator: validator,
      focusNode: focusNode,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]')),
        LengthLimitingTextInputFormatter(50),
      ],
    );
  }
  
  /// Factory constructor for phone input
  factory PremiumTextField.phone({
    TextEditingController? controller,
    String? hintText,
    String? errorText,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    FocusNode? focusNode,
  }) {
    return PremiumTextField(
      controller: controller,
      hintText: hintText ?? '07X XXX XXXX',
      errorText: errorText,
      prefixIcon: Icons.phone_outlined,
      keyboardType: TextInputType.phone,
      onChanged: onChanged,
      validator: validator,
      focusNode: focusNode,
      inputFormatters: [
        UgandaPhoneFormatter(),
        LengthLimitingTextInputFormatter(12), // "07X XXX XXXX" format
      ],
    );
  }
  
  /// Factory constructor for address input
  factory PremiumTextField.address({
    TextEditingController? controller,
    String? hintText,
    String? errorText,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
    VoidCallback? onTap,
    String? Function(String?)? validator,
    FocusNode? focusNode,
    bool readOnly = false,
  }) {
    return PremiumTextField(
      controller: controller,
      hintText: hintText ?? 'Delivery Address',
      errorText: errorText,
      prefixIcon: Icons.location_on_outlined,
      suffixIcon: suffixIcon,
      keyboardType: TextInputType.streetAddress,
      textCapitalization: TextCapitalization.words,
      readOnly: readOnly,
      onChanged: onChanged,
      onTap: onTap,
      validator: validator,
      focusNode: focusNode,
      maxLines: 2,
    );
  }
  
  /// Factory constructor for notes input
  factory PremiumTextField.notes({
    TextEditingController? controller,
    String? hintText,
    String? errorText,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    FocusNode? focusNode,
    int maxLines = 3,
  }) {
    return PremiumTextField(
      controller: controller,
      hintText: hintText ?? 'Notes (optional)',
      errorText: errorText,
      prefixIcon: Icons.note_outlined,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      onChanged: onChanged,
      validator: validator,
      focusNode: focusNode,
      maxLines: maxLines,
      maxLength: 200,
    );
  }
  
  @override
  State<PremiumTextField> createState() => _PremiumTextFieldState();
}

class _PremiumTextFieldState extends State<PremiumTextField> {
  late FocusNode _focusNode;
  bool _hasFocus = false;
  
  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
  }
  
  @override
  void dispose() {
    if (widget.focusNode == null) {
      _focusNode.dispose();
    } else {
      _focusNode.removeListener(_handleFocusChange);
    }
    super.dispose();
  }
  
  void _handleFocusChange() {
    setState(() {
      _hasFocus = _focusNode.hasFocus;
    });
  }
  
  double _getHeight(BuildContext context) {
    if (widget.height != null) return widget.height!;
    
    final screenHeight = MediaQuery.of(context).size.height;
    final baseHeight = screenHeight > AppConstants.smallScreenHeight ? 52.0 : 48.0;
    
    return widget.maxLines > 1 ? baseHeight * widget.maxLines * 0.8 : baseHeight;
  }
  
  EdgeInsets _getContentPadding(BuildContext context) {
    if (widget.contentPadding != null) return widget.contentPadding!;
    
    final screenHeight = MediaQuery.of(context).size.height;
    final verticalPadding = screenHeight > AppConstants.smallScreenHeight ? 16.0 : 14.0;
    
    return EdgeInsets.symmetric(
      horizontal: AppConstants.defaultPadding,
      vertical: verticalPadding,
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.labelText != null) ...[
          Text(
            widget.labelText!,
            style: AppTypography.labelMedium(context),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          height: _getHeight(context),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
            boxShadow: _hasFocus ? AppTheme.mediumShadow : AppTheme.lightShadow,
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            obscureText: widget.obscureText,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            inputFormatters: widget.inputFormatters,
            onChanged: widget.onChanged,
            onTap: widget.onTap,
            style: AppTypography.bodyLarge(context).copyWith(
              fontWeight: FontWeight.w600,
              color: widget.enabled ? AppColors.textPrimary : AppColors.textDisabled,
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: AppTypography.hint(context),
              prefixIcon: widget.prefixIcon != null
                  ? Icon(
                      widget.prefixIcon,
                      color: _hasFocus 
                          ? AppColors.primary 
                          : AppColors.textSecondary,
                      size: 20,
                    )
                  : null,
              suffixIcon: widget.suffixIcon,
              filled: true,
              fillColor: widget.enabled 
                  ? AppColors.surface 
                  : AppColors.surfaceVariant,
              contentPadding: _getContentPadding(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                borderSide: BorderSide(
                  color: hasError ? AppColors.borderError : AppColors.border,
                  width: 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                borderSide: BorderSide(
                  color: hasError ? AppColors.borderError : AppColors.border,
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                borderSide: BorderSide(
                  color: hasError ? AppColors.borderError : AppColors.borderFocused,
                  width: 2,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                borderSide: const BorderSide(
                  color: AppColors.borderError,
                  width: 1,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                borderSide: const BorderSide(
                  color: AppColors.borderError,
                  width: 2,
                ),
              ),
              counterText: widget.maxLength != null ? '' : null,
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              widget.errorText!,
              style: AppTypography.error(context),
            ),
          ),
        ],
      ],
    );
  }
}