import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

class AdminProductBioSpecsSection extends StatelessWidget {
  const AdminProductBioSpecsSection({
    required this.enabled,
    required this.fieldErrors,
    required this.potSizeCtrl,
    required this.leafCtrl,
    required this.mediumCtrl,
    required this.careCtrl,
    required this.butuhKemasanProtektif,
    required this.isActive,
    required this.onProtectiveChanged,
    required this.onActiveChanged,
    super.key,
  });

  final bool enabled;
  final Map<String, String> fieldErrors;
  final TextEditingController potSizeCtrl;
  final TextEditingController leafCtrl;
  final TextEditingController mediumCtrl;
  final TextEditingController careCtrl;
  final bool butuhKemasanProtektif;
  final bool isActive;
  final ValueChanged<bool> onProtectiveChanged;
  final ValueChanged<bool> onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Spesifikasi Biologis (Opsional)', style: AppTypography.cardTitle),
        const SizedBox(height: AppSpacing.smMd),
        TextFormField(
          controller: potSizeCtrl,
          enabled: enabled,
          decoration: InputDecoration(
            labelText: 'Ukuran Pot (mis. Pot 20 cm)',
            errorText: fieldErrors['pot_size'],
          ),
          validator: (v) => (v ?? '').trim().length > 60
              ? 'Ukuran pot maksimal 60 karakter.'
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          controller: leafCtrl,
          enabled: enabled,
          decoration: InputDecoration(
            labelText: 'Kondisi Daun',
            errorText: fieldErrors['leaf_condition'],
          ),
          validator: (v) => (v ?? '').trim().length > 120
              ? 'Kondisi daun maksimal 120 karakter.'
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          controller: mediumCtrl,
          enabled: enabled,
          decoration: InputDecoration(
            labelText: 'Media Tanam',
            errorText: fieldErrors['growing_medium'],
          ),
          validator: (v) => (v ?? '').trim().length > 120
              ? 'Media tanam maksimal 120 karakter.'
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          controller: careCtrl,
          enabled: enabled,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: 'Tips Perawatan Awal',
            errorText: fieldErrors['care_tips'],
          ),
          validator: (v) => (v ?? '').trim().length > 3000
              ? 'Tips perawatan maksimal 3000 karakter.'
              : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Butuh Kemasan Protektif'),
          subtitle: Text(
            'Aktifkan untuk tanaman hidup agar biaya kemasan dihitung saat pengiriman ekspedisi.',
            style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
          ),
          value: butuhKemasanProtektif,
          onChanged: enabled ? onProtectiveChanged : null,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tampilkan di Etalase (Aktif)'),
          value: isActive,
          onChanged: enabled ? onActiveChanged : null,
        ),
      ],
    );
  }
}
