import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/splash_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/auth_text_field.dart';

/// Layar Masuk Akun (02 — Login pada Penpot v2).
class LoginPage extends StatefulWidget {
  const LoginPage({
    this.onBack,
    this.onForgotPassword,
    this.onRegister,
    this.onLoginSuccess,
    super.key,
  });

  final VoidCallback? onBack;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onRegister;
  final ValueChanged<AuthUser>? onLoginSuccess;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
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
    context.read<LoginCubit>().submit(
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
      body: BlocConsumer<LoginCubit, LoginState>(
        listener: (context, state) {
          if (state is LoginSuccess) {
            widget.onLoginSuccess?.call(state.user);
          }
        },
        builder: (context, state) {
          final isLoading = state is LoginLoading;
          final failure = state is LoginFailure ? state.failure : null;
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
                    Row(
                      children: [
                        Image.asset(
                          SplashPage.logoAssetPath,
                          width: 44,
                          height: 62,
                          fit: BoxFit.contain,
                          semanticLabel: 'Logo Tunas Mekar Jaya',
                        ),
                        const SizedBox(width: AppSpacing.smMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Masuk ke Akun',
                                style: AppTypography.pageHeading,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Tunas Mekar Jaya',
                                style: AppTypography.body.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.stateSuccess,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Masuk untuk menyimpan tanaman favorit, memantau pesanan, dan melanjutkan transaksi.',
                      style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    ),
                    if (failure != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      AuthStatusBanner.error(message: failure.message),
                    ],
                    const SizedBox(height: AppSpacing.lg),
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
                      hintText: 'Masukkan kata sandi',
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: isLoading ? null : (_) => _handleSubmit(),
                      maxLength: 72,
                      enabled: !isLoading,
                      errorText: fieldErrors['password'],
                      validator: AuthFormValidator.validateLoginPassword,
                      autofillHints: const [AutofillHints.password],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: isLoading ? null : widget.onForgotPassword,
                        child: const Text('Lupa Kata Sandi?'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AuthPrimaryButton(
                      label: 'Masuk',
                      isLoading: isLoading,
                      onPressed: _handleSubmit,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Belum punya akun?',
                          style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                        ),
                        TextButton(
                          onPressed: isLoading ? null : widget.onRegister,
                          child: const Text('Daftar Sekarang'),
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
