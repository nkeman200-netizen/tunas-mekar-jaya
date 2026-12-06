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
    super.key,
  });

  final AuthUser user;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;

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
        const Text('Keamanan Akun', style: AppTypography.cardTitle),
        const SizedBox(height: AppSpacing.sm),
        Material(
          color: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            side: const BorderSide(color: AppColors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            minTileHeight: AppSpacing.minTapTarget,
            leading: const Icon(Icons.lock_outline, color: AppColors.inkPrimary),
            title: const Text('Ubah Kata Sandi', style: AppTypography.body),
            trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
            onTap: onChangePassword,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceWarmPaper,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Profil & Buku Alamat', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Menu ubah profil, buku alamat pengiriman, dan pusat bantuan akan aktif pada tahap berikutnya.',
                style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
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
