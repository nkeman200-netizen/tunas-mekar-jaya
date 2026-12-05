import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/auth_text_field.dart';

/// Layar Ubah Kata Sandi (06 — Ubah Kata Sandi pada Penpot v2, rotasi token 4A).
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    this.onSuccess,
    super.key,
  });

  final VoidCallback? onSuccess;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<ChangePasswordCubit>().submit(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ubah Kata Sandi'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<ChangePasswordCubit, ChangePasswordState>(
        listener: (context, state) {
          if (state is ChangePasswordSuccess) {
            widget.onSuccess?.call();
          }
        },
        builder: (context, state) {
          final isLoading = state is ChangePasswordLoading;
          final failure = state is ChangePasswordFailure ? state.failure : null;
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
                      'Setelah disimpan, perangkat lain akan otomatis keluar demi keamanan akunmu.',
                      style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    ),
                    if (failure != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      AuthStatusBanner.error(message: failure.message),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AuthTextField(
                      label: 'Kata Sandi Saat Ini',
                      controller: _currentPasswordController,
                      hintText: 'Masukkan kata sandi saat ini',
                      isPassword: true,
                      textInputAction: TextInputAction.next,
                      maxLength: 72,
                      enabled: !isLoading,
                      errorText: fieldErrors['current_password'],
                      validator: AuthFormValidator.validateLoginPassword,
                      autofillHints: const [AutofillHints.password],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AuthTextField(
                      label: 'Kata Sandi Baru',
                      controller: _newPasswordController,
                      hintText: 'Buat kata sandi baru',
                      helperText: 'Minimal 8 karakter dan berbeda dari sebelumnya.',
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: isLoading ? null : (_) => _handleSubmit(),
                      maxLength: 72,
                      enabled: !isLoading,
                      errorText: fieldErrors['new_password'],
                      validator: AuthFormValidator.validateNewPassword,
                      autofillHints: const [AutofillHints.newPassword],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AuthPrimaryButton(
                      label: 'Simpan Kata Sandi',
                      isLoading: isLoading,
                      onPressed: _handleSubmit,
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
