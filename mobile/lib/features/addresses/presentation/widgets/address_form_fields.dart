import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/validation/contact_validators.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/widgets/region_selector_section.dart';

class AddressFormFields extends StatelessWidget {
  const AddressFormFields({
    required this.formKey,
    required this.state,
    required this.isEditMode,
    required this.showRegionErrors,
    required this.labelCtrl,
    required this.recipientCtrl,
    required this.phoneCtrl,
    required this.postalCtrl,
    required this.fullAddrCtrl,
    required this.notesCtrl,
    required this.onSubmit,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final AddressFormState state;
  final bool isEditMode;
  final bool showRegionErrors;
  final TextEditingController labelCtrl;
  final TextEditingController recipientCtrl;
  final TextEditingController phoneCtrl;
  final TextEditingController postalCtrl;
  final TextEditingController fullAddrCtrl;
  final TextEditingController notesCtrl;
  final VoidCallback onSubmit;

  static const Set<String> _knownFormFieldKeys = {
    'label',
    'recipient_name',
    'recipient_phone',
    'province_id',
    'city_id',
    'subdistrict_id',
    'postal_code',
    'full_address',
    'handling_notes',
    'is_default',
  };

  String? _resolveBannerMessage(
    AppFailure? failure,
    Map<String, String> fieldErrors,
  ) {
    if (failure == null) {
      return null;
    }
    if (fieldErrors.containsKey('addresses')) {
      return fieldErrors['addresses'];
    }
    final hasKnownFieldError = fieldErrors.keys.any(_knownFormFieldKeys.contains);
    if (fieldErrors.isEmpty || !hasKnownFieldError) {
      return failure.message;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final failure = state.submitFailure;
    final fieldErrors = failure is ValidationFailure
        ? failure.fieldErrors
        : const <String, String>{};
    final bannerMsg = _resolveBannerMessage(failure, fieldErrors);
    final enabled = !state.isSubmitting;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (bannerMsg != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.smMd),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarmPaper,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                    border: Border.all(color: AppColors.stateDanger),
                  ),
                  child: Text(
                    bannerMsg,
                    style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              TextFormField(
                controller: labelCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Label Alamat (Opsional)',
                  hintText: 'Contoh: Rumah, Kantor',
                  errorText: fieldErrors['label'],
                ),
                validator: (v) => ContactValidators.validateOptionalText(
                  v,
                  fieldLabel: 'Label alamat',
                  maxLength: 60,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: recipientCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Nama Penerima',
                  errorText: fieldErrors['recipient_name'],
                ),
                validator: (v) => ContactValidators.validateRequiredName(
                  v,
                  label: 'Nama penerima',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: phoneCtrl,
                enabled: enabled,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Nomor Telepon Penerima',
                  errorText: fieldErrors['recipient_phone'],
                ),
                validator: (v) => ContactValidators.validatePhone(v, required: true),
              ),
              const SizedBox(height: AppSpacing.md),
              RegionSelectorSection(
                state: state,
                fieldErrors: fieldErrors,
                enabled: enabled,
                showMissingSelectionErrors: showRegionErrors,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: postalCtrl,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Kode Pos (Opsional)',
                  errorText: fieldErrors['postal_code'],
                ),
                validator: ContactValidators.validatePostalCode,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: fullAddrCtrl,
                enabled: enabled,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Alamat Lengkap',
                  hintText: 'Nama jalan, nomor rumah, RT/RW, patokan',
                  errorText: fieldErrors['full_address'],
                ),
                validator: ContactValidators.validateFullAddress,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: notesCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Catatan Penanganan Tanaman (Opsional)',
                  hintText: 'Contoh: Taruh di teras teduh, paket tanaman hidup',
                  errorText: fieldErrors['handling_notes'],
                ),
                validator: (v) => ContactValidators.validateOptionalText(
                  v,
                  fieldLabel: 'Catatan penanganan',
                  maxLength: 255,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                key: const Key('address_form_default_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Jadikan Alamat Utama', style: AppTypography.body),
                subtitle: state.isDefaultLocked
                    ? Text(
                        'Alamat utama tidak dapat dinonaktifkan langsung. Gunakan aksi "Jadikan Utama" pada alamat lain.',
                        style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
                      )
                    : !isEditMode
                        ? Text(
                            'Alamat pertama Anda akan otomatis dijadikan alamat utama oleh sistem.',
                            style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
                          )
                        : null,
                value: state.isDefault,
                onChanged: (enabled && !state.isDefaultLocked)
                    ? (val) => context.read<AddressFormCubit>().setIsDefault(val)
                    : null,
              ),
              if (fieldErrors['is_default'] != null)
                Text(
                  fieldErrors['is_default']!,
                  style: AppTypography.caption.copyWith(color: AppColors.stateDanger),
                ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('address_form_submit_btn'),
                  onPressed: enabled ? onSubmit : null,
                  child: state.isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.canvasBg,
                          ),
                        )
                      : Text(isEditMode ? 'Simpan Perubahan' : 'Simpan Alamat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
