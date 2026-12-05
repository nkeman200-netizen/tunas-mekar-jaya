import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/auth_text_field.dart';

/// Argumen navigasi null-safe via `state.extra` (0 PII di URL).
class ResetPasswordArgs {
  const ResetPasswordArgs({
    this.email = '',
    this.otpJustSent = false,
  });

  final String email;
  final bool otpJustSent;
}

/// Layar Reset Kata Sandi & Timer Mundur Live (05 — Reset Kata Sandi pada Penpot v2).
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({
    this.initialEmail = '',
    this.onResetSuccess,
    super.key,
  });

  final String initialEmail;
  final VoidCallback? onResetSuccess;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _emailController;
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<ResetPasswordCubit>().submit(
          email: _emailController.text,
          otp: _otpController.text,
          newPassword: _newPasswordController.text,
        );
  }

  void _handleResendOtp() {
    if (!(_emailFieldKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<ResetPasswordCubit>().resendOtp(
          email: _emailController.text.trim(),
        );
  }

  String _formatMmSs(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = (safe ~/ 60).toString().padLeft(2, '0');
    final seconds = (safe % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Atur Ulang Kata Sandi'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<ResetPasswordCubit, ResetPasswordState>(
        listener: (context, state) {
          if (state.status == ResetPasswordStatus.success) {
            widget.onResetSuccess?.call();
          }
        },
        builder: (context, state) {
          final isBusy = state.isBusy;
          final isResending = state.status == ResetPasswordStatus.resending;
          final failure = state.failure;
          final fieldErrors =
              failure is ValidationFailure ? failure.fieldErrors : const <String, String>{};

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state.showOtpSentBanner) ...[
                      const AuthStatusBanner.success(
                        message:
                            'Jika email terdaftar, kode OTP 6 digit telah dikirim. Cek kotak masuk atau folder spam.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (failure != null) ...[
                      AuthStatusBanner.error(message: failure.message),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AuthTextField(
                      label: 'Email',
                      fieldKey: _emailFieldKey,
                      controller: _emailController,
                      hintText: 'contoh@email.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      maxLength: 191,
                      enabled: !isBusy,
                      errorText: fieldErrors['email'],
                      validator: AuthFormValidator.validateEmail,
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Kode OTP (6 Digit)',
                      controller: _otpController,
                      hintText: '000000',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      maxLength: 6,
                      enabled: !isBusy,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: AppTypography.tabularMeta.copyWith(
                        fontSize: 18,
                        letterSpacing: 4,
                      ),
                      errorText: fieldErrors['otp'],
                      validator: AuthFormValidator.validateOtp,
                      autofillHints: const [AutofillHints.oneTimeCode],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          if (state.ttlSeconds > 0)
                            Text(
                              'Berlaku ${_formatMmSs(state.ttlSeconds)}',
                              style: AppTypography.tabularMeta.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.stateWarning,
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          if (state.resendCooldownSeconds > 0)
                            Text(
                              'Kirim ulang dalam ${_formatMmSs(state.resendCooldownSeconds)}',
                              style: AppTypography.tabularMeta.copyWith(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: isBusy ? null : _handleResendOtp,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(44, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              child: Text(
                                isResending ? 'Mengirim ulang...' : 'Kirim Ulang Kode',
                                style: AppTypography.caption.copyWith(
                                  color: isBusy
                                      ? AppColors.inkSecondary
                                      : AppColors.brandSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Kata Sandi Baru',
                      controller: _newPasswordController,
                      hintText: 'Buat kata sandi baru',
                      helperText: 'Minimal 8 karakter.',
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: isBusy ? null : (_) => _handleSubmit(),
                      maxLength: 72,
                      enabled: !isBusy,
                      errorText: fieldErrors['new_password'],
                      validator: AuthFormValidator.validateNewPassword,
                      autofillHints: const [AutofillHints.newPassword],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AuthPrimaryButton(
                      label: 'Simpan Kata Sandi Baru',
                      isLoading: state.status == ResetPasswordStatus.submitting,
                      onPressed: isBusy ? null : _handleSubmit,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
