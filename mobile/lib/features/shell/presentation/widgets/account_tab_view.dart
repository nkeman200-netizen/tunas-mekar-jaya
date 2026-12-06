import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// Konten Tab Akun Customer terautentikasi (tanpa badge/label role publik — Penpot 08d).
class AccountTabView extends StatelessWidget {
  const AccountTabView({
    required this.user,
    required this.onChangePassword,
    required this.onLogout,
    this.onEditProfile,
    this.onAddresses,
    this.onHelp,
    super.key,
  });

  final AuthUser user;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;
  final VoidCallback? onEditProfile;
  final VoidCallback? onAddresses;
  final VoidCallback? onHelp;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) {
      return 'TM';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.surfaceBotanicalTint,
                child: Text(
                  _initials(user.name),
                  style: AppTypography.cardTitle.copyWith(
                    color: AppColors.stateSuccess,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.smMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.name, style: AppTypography.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: AppTypography.caption,
                    ),
                    if (user.phone != null && user.phone!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        user.phone!,
                        style: AppTypography.tabularMeta.copyWith(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text('Akun & Bantuan', style: AppTypography.cardTitle),
        const SizedBox(height: AppSpacing.sm),
        Material(
          color: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            side: const BorderSide(color: AppColors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                minTileHeight: AppSpacing.minTapTarget,
                leading: const Icon(Icons.person_outline, color: AppColors.inkPrimary),
                title: const Text('Edit Profil', style: AppTypography.body),
                trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
                onTap: onEditProfile,
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              ListTile(
                minTileHeight: AppSpacing.minTapTarget,
                leading: const Icon(Icons.location_on_outlined, color: AppColors.inkPrimary),
                title: const Text('Buku Alamat', style: AppTypography.body),
                trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
                onTap: onAddresses,
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              ListTile(
                minTileHeight: AppSpacing.minTapTarget,
                leading: const Icon(Icons.lock_outline, color: AppColors.inkPrimary),
                title: const Text('Ubah Kata Sandi', style: AppTypography.body),
                trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
                onTap: onChangePassword,
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              ListTile(
                minTileHeight: AppSpacing.minTapTarget,
                leading: const Icon(Icons.help_outline, color: AppColors.inkPrimary),
                title: const Text('Pusat Bantuan (FAQ & WhatsApp)', style: AppTypography.body),
                trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
                onTap: onHelp,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onLogout,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.stateDanger,
              side: const BorderSide(color: AppColors.stateDanger, width: 1.5),
            ),
            child: const Text('Keluar'),
          ),
        ),
      ],
    );
  }
}
