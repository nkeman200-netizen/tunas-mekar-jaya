import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/auth_text_field.dart';

/// Layar Lupa Kata Sandi (04 — Lupa Kata Sandi pada Penpot v2, bebas teks redundan).
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({
    this.onOtpSent,
    this.onAlreadyHaveOtp,
    super.key,
  });

  final ValueChanged<String>? onOtpSent;
  final ValueChanged<String>? onAlreadyHaveOtp;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<ForgotPasswordCubit>().submit(email: _emailController.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lupa Kata Sandi'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<ForgotPasswordCubit, ForgotPasswordState>(
        listener: (context, state) {
          if (state is ForgotPasswordSuccess) {
            widget.onOtpSent?.call(state.email);
          }
        },
        builder: (context, state) {
          final isLoading = state is ForgotPasswordLoading;
          final failure = state is ForgotPasswordFailure ? state.failure : null;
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
                    Text(
                      'Masukkan email akunmu untuk menerima kode OTP 6 digit pengaturan ulang kata sandi.',
                      style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    ),
                    if (failure != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      AuthStatusBanner.error(message: failure.message),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'contoh@email.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: isLoading ? null : (_) => _handleSubmit(),
                      maxLength: 191,
                      enabled: !isLoading,
                      errorText: fieldErrors['email'],
                      validator: AuthFormValidator.validateEmail,
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AuthPrimaryButton(
                      label: 'Kirim Kode OTP',
                      isLoading: isLoading,
                      onPressed: _handleSubmit,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Center(
                      child: TextButton(
                        onPressed: isLoading
                            ? null
                            : () => widget.onAlreadyHaveOtp?.call(_emailController.text.trim()),
                        child: const Text('Sudah punya kode OTP? Masukkan di sini'),
                      ),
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
