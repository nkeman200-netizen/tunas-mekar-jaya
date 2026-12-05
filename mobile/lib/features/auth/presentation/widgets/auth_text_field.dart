import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

/// Input teks modular sesuai DESIGN.md dengan toggle sandi & hygiene keyboard.
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hintText,
    this.helperText,
    this.errorText,
    this.validator,
    this.isPassword = false,
    this.autocorrect,
    this.enableSuggestions,
    this.keyboardType,
    this.textInputAction,
    this.onFieldSubmitted,
    this.maxLength,
    this.inputFormatters,
    this.style,
    this.enabled = true,
    this.autofillHints,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final String? Function(String?)? validator;
  final bool isPassword;
  final bool? autocorrect;
  final bool? enableSuggestions;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final TextStyle? style;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _obscured = true;

  bool get _disableKeyboardHints =>
      widget.isPassword ||
      widget.keyboardType == TextInputType.emailAddress ||
      widget.keyboardType == TextInputType.number;

  @override
  Widget build(BuildContext context) {
    final effectiveAutocorrect = widget.autocorrect ?? !_disableKeyboardHints;
    final effectiveSuggestions =
        widget.enableSuggestions ?? !_disableKeyboardHints;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: AppTypography.body.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: widget.fieldKey,
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: widget.isPassword ? _obscured : false,
          autocorrect: effectiveAutocorrect,
          enableSuggestions: effectiveSuggestions,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onFieldSubmitted,
          maxLength: widget.maxLength,
          inputFormatters: widget.inputFormatters,
          autofillHints: widget.autofillHints,
          style: widget.style ?? AppTypography.body,
          validator: widget.validator,
          decoration: InputDecoration(
            hintText: widget.hintText,
            helperText: widget.helperText,
            errorText: widget.errorText,
            counterText: '',
            suffixIcon: widget.isPassword
                ? IconButton(
                    tooltip: _obscured ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                    onPressed: widget.enabled
                        ? () => setState(() => _obscured = !_obscured)
                        : null,
                    icon: Icon(
                      _obscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.inkSecondary,
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

/// Banner status datar (error/sukses) sesuai palet semantik DESIGN.md.
class AuthStatusBanner extends StatelessWidget {
  const AuthStatusBanner.error({required this.message, super.key})
      : isSuccess = false;

  const AuthStatusBanner.success({required this.message, super.key})
      : isSuccess = true;

  final String message;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final accent = isSuccess ? AppColors.stateSuccess : AppColors.stateDanger;
    final bg = isSuccess ? AppColors.surfaceBotanicalTint : AppColors.surfaceWarmPaper;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
        border: Border.all(color: accent),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_outline : Icons.error_outline,
            size: 18,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.caption.copyWith(
                color: accent,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol CTA utama dengan indikator loading & double-submit lock.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }
}
