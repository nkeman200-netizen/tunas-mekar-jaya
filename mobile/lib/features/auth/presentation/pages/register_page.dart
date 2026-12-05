import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/auth_text_field.dart';

/// Layar Registrasi 3 field ringkas (03 — Register pada Penpot v2, tanpa No WA & nol diksi role).
class RegisterPage extends StatefulWidget {
  const RegisterPage({
    this.onBack,
    this.onLogin,
    this.onRegisterSuccess,
    super.key,
  });

  final VoidCallback? onBack;
  final VoidCallback? onLogin;
  final ValueChanged<AuthUser>? onRegisterSuccess;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<RegisterCubit>().submit(
          name: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: _handleBack,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: BlocConsumer<RegisterCubit, RegisterState>(
        listener: (context, state) {
          if (state is RegisterSuccess) {
            widget.onRegisterSuccess?.call(state.user);
          }
        },
        builder: (context, state) {
          final isLoading = state is RegisterLoading;
          final failure = state is RegisterFailure ? state.failure : null;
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
                    const Text('Buat Akun', style: AppTypography.pageHeading),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Lengkapi data singkat ini untuk mulai memesan tanaman hias di Tunas Mekar Jaya.',
                      style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    ),
                    if (failure != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      AuthStatusBanner.error(message: failure.message),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AuthTextField(
                      label: 'Nama Lengkap',
                      controller: _nameController,
                      hintText: 'Masukkan nama lengkap',
                      textInputAction: TextInputAction.next,
                      maxLength: 120,
                      enabled: !isLoading,
                      errorText: fieldErrors['name'],
                      validator: AuthFormValidator.validateName,
                      autofillHints: const [AutofillHints.name],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'contoh@email.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      maxLength: 191,
                      enabled: !isLoading,
                      errorText: fieldErrors['email'],
                      validator: AuthFormValidator.validateEmail,
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Kata Sandi',
                      controller: _passwordController,
                      hintText: 'Buat kata sandi',
                      helperText: 'Minimal 8 karakter.',
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: isLoading ? null : (_) => _handleSubmit(),
                      maxLength: 72,
                      enabled: !isLoading,
                      errorText: fieldErrors['password'],
                      validator: AuthFormValidator.validateNewPassword,
                      autofillHints: const [AutofillHints.newPassword],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AuthPrimaryButton(
                      label: 'Daftar',
                      isLoading: isLoading,
                      onPressed: _handleSubmit,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Sudah punya akun?',
                          style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                        ),
                        TextButton(
                          onPressed: isLoading ? null : widget.onLogin,
                          child: const Text('Masuk'),
                        ),
                      ],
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
