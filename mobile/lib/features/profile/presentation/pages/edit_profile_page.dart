import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/validation/contact_validators.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_state.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    required this.initialUser,
    required this.onSuccess,
    this.onBack,
    super.key,
  });

  final AuthUser initialUser;
  final ValueChanged<AuthUser> onSuccess;
  final VoidCallback? onBack;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialUser.name);
    _phoneController = TextEditingController(text: widget.initialUser.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<EditProfileCubit>().submit(
          name: _nameController.text,
          phone: _phoneController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Edit Profil'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<EditProfileCubit, EditProfileState>(
        listener: (context, state) {
          if (state is EditProfileSuccess) {
            widget.onSuccess(state.user);
          }
        },
        builder: (context, state) {
          final isLoading = state is EditProfileLoading;
          final failure = state is EditProfileFailure ? state.failure : null;
          final fieldErrors = failure is ValidationFailure
              ? failure.fieldErrors
              : const <String, String>{};

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWarmPaper,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Email Akun (Tetap)', style: AppTypography.caption),
                          const SizedBox(height: AppSpacing.xs),
                          Text(widget.initialUser.email, style: AppTypography.cardTitle),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Email login bersifat tetap demi keamanan transaksi.',
                            style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (failure != null && fieldErrors.isEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.smMd),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWarmPaper,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                          border: Border.all(color: AppColors.stateDanger),
                        ),
                        child: Text(
                          failure.message,
                          style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('edit_profile_name_field'),
                      controller: _nameController,
                      enabled: !isLoading,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Nama Lengkap',
                        errorText: fieldErrors['name'],
                      ),
                      validator: (v) => ContactValidators.validateRequiredName(v, label: 'Nama lengkap'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('edit_profile_phone_field'),
                      controller: _phoneController,
                      enabled: !isLoading,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => isLoading ? null : _handleSubmit(),
                      decoration: InputDecoration(
                        labelText: 'Nomor Telepon / WhatsApp (Opsional)',
                        hintText: 'Contoh: 081234567890',
                        helperText: 'Kosongkan jika ingin menghapus nomor telepon.',
                        errorText: fieldErrors['phone'],
                      ),
                      validator: (v) => ContactValidators.validatePhone(v, required: false),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        key: const Key('edit_profile_submit_btn'),
                        onPressed: isLoading ? null : _handleSubmit,
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.canvasBg),
                              )
                            : const Text('Simpan Perubahan'),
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
