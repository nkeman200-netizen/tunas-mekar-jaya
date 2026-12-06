import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_state.dart';

class AdminStoreSettingsForm extends StatelessWidget {
  const AdminStoreSettingsForm({
    required this.formKey,
    required this.state,
    required this.storeNameCtrl,
    required this.feeCtrl,
    required this.whatsappCtrl,
    required this.addressCtrl,
    required this.originProvCtrl,
    required this.originCityCtrl,
    required this.originSubCtrl,
    required this.originLabelCtrl,
    required this.onSubmit,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final AdminStoreSettingsState state;
  final TextEditingController storeNameCtrl;
  final TextEditingController feeCtrl;
  final TextEditingController whatsappCtrl;
  final TextEditingController addressCtrl;
  final TextEditingController originProvCtrl;
  final TextEditingController originCityCtrl;
  final TextEditingController originSubCtrl;
  final TextEditingController originLabelCtrl;
  final VoidCallback onSubmit;

  bool _hasAnyOriginInput() =>
      originProvCtrl.text.trim().isNotEmpty ||
      originCityCtrl.text.trim().isNotEmpty ||
      originSubCtrl.text.trim().isNotEmpty;

  String? _validateOriginId(String? value, String label) {
    final trimmed = (value ?? '').trim();
    if (!_hasAnyOriginInput() && trimmed.isEmpty) {
      return null;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1 || parsed > 4294967295) {
      return '$label wajib angka bulat positif.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final failure = state.submitFailure;
    final fieldErrors = failure is ValidationFailure
        ? failure.fieldErrors
        : const <String, String>{};
    final enabled = !state.isSubmitting;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (failure != null && fieldErrors.isEmpty) ...[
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
                const SizedBox(height: AppSpacing.md),
              ],
              const Text('Identitas & Kemasan Protektif', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('store_settings_name_input'),
                controller: storeNameCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Nama Toko',
                  errorText: fieldErrors['store_name'],
                ),
                validator: (v) =>
                    ((v ?? '').trim().length < 2 || (v ?? '').trim().length > 120)
                        ? 'Nama toko harus 2–120 karakter.'
                        : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('store_settings_fee_input'),
                controller: feeCtrl,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Biaya Kemasan Protektif per Tanaman (Rp)',
                  errorText: fieldErrors['protective_packaging_fee'],
                ),
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  return (n == null || n < 0 || n > 10000000)
                      ? 'Masukkan nominal 0 hingga 10.000.000.'
                      : null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('store_settings_wa_input'),
                controller: whatsappCtrl,
                enabled: enabled,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Nomor WhatsApp Toko (08... / 628...)',
                  errorText: fieldErrors['whatsapp_number'],
                ),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'[\s\-\+\(\)]'), '');
                  return (digits.length < 10 || digits.length > 15)
                      ? 'Nomor WhatsApp harus 10–15 digit valid.'
                      : null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('store_settings_address_input'),
                controller: addressCtrl,
                enabled: enabled,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Alamat Lengkap Kios',
                  errorText: fieldErrors['store_address'],
                ),
                validator: (v) =>
                    ((v ?? '').trim().length < 5 || (v ?? '').trim().length > 1000)
                        ? 'Alamat toko harus 5–1000 karakter.'
                        : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text('Origin Pengiriman RajaOngkir V2', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Isi ketiga ID wilayah dan label lokasi secara lengkap, atau kosongkan semuanya.',
                style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
              ),
              const SizedBox(height: AppSpacing.smMd),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: originProvCtrl,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'ID Provinsi',
                        errorText: fieldErrors['origin_province_id'],
                      ),
                      validator: (v) => _validateOriginId(v, 'ID Provinsi'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: originCityCtrl,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'ID Kota',
                        errorText: fieldErrors['origin_city_id'],
                      ),
                      validator: (v) => _validateOriginId(v, 'ID Kota'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: originSubCtrl,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'ID Kec.',
                        errorText: fieldErrors['origin_subdistrict_id'],
                      ),
                      validator: (v) => _validateOriginId(v, 'ID Kec.'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: originLabelCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Label Wilayah Asal (mis. Cilacap Tengah, Kab. Cilacap)',
                  errorText: fieldErrors['origin_label'],
                ),
                validator: (v) {
                  final trimmed = (v ?? '').trim();
                  if (_hasAnyOriginInput() && trimmed.isEmpty) {
                    return 'Label wilayah wajib diisi jika ID origin terisi.';
                  }
                  if (trimmed.length > 255) {
                    return 'Label maksimal 255 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('store_settings_save_btn'),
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
                      : const Text('Simpan Pengaturan Toko'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
