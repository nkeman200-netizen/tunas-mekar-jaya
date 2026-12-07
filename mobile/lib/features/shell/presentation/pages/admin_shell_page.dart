import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';

class _AdminMenuItem {
  const _AdminMenuItem({
    required this.path,
    required this.label,
    required this.icon,
  });

  final String path;
  final String label;
  final IconData icon;
}

/// Mode Admin adaptif: Staff melihat 4 modul operasional; Owner melihat 9 modul (RULE-11).
class AdminShellPage extends StatelessWidget {
  const AdminShellPage({
    required this.user,
    required this.currentPath,
    required this.onSelectModule,
    required this.onChangePassword,
    required this.onLogout,
    this.onOpenNotifications,
    this.dashboardSection,
    super.key,
  });

  final AuthUser user;
  final String currentPath;
  final ValueChanged<String> onSelectModule;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;
  final VoidCallback? onOpenNotifications;
  final Widget? dashboardSection;

  static const List<_AdminMenuItem> _staffModules = [
    _AdminMenuItem(path: AppRoutes.admin, label: 'Dashboard', icon: Icons.grid_view_outlined),
    _AdminMenuItem(path: AppRoutes.adminCatalog, label: 'Katalog & Stok', icon: Icons.eco_outlined),
    _AdminMenuItem(path: AppRoutes.adminOrders, label: 'Pesanan Masuk', icon: Icons.inventory_2_outlined),
    _AdminMenuItem(path: AppRoutes.adminReviews, label: 'Ulasan Pembeli', icon: Icons.star_border),
  ];

  static const List<_AdminMenuItem> _ownerModules = [
    _AdminMenuItem(path: AppRoutes.adminOwnerCancellations, label: 'Persetujuan Batal & Refund', icon: Icons.refresh_outlined),
    _AdminMenuItem(path: AppRoutes.adminOwnerVouchers, label: 'Voucher Diskon', icon: Icons.local_offer_outlined),
    _AdminMenuItem(path: AppRoutes.adminOwnerStaff, label: 'Akun Karyawan', icon: Icons.group_outlined),
    _AdminMenuItem(path: AppRoutes.adminOwnerSettings, label: 'Pengaturan Toko', icon: Icons.settings_outlined),
    _AdminMenuItem(path: AppRoutes.adminOwnerReports, label: 'Laporan Penjualan', icon: Icons.bar_chart_outlined),
  ];

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) {
      return 'AD';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  int _resolveUnreadCount(BuildContext context) {
    try {
      return context.select<UnreadNotificationsCubit, int>(
        (cubit) => cubit.state.unreadCount,
      );
    } catch (_) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = user.role == AuthUserRole.owner;
    final roleLabel = isOwner ? 'Pemilik Toko' : 'Staff Operasional';
    final roleColor = isOwner ? AppColors.brandSecondary : AppColors.stateSuccess;
    final unreadCount = onOpenNotifications != null ? _resolveUnreadCount(context) : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mode Admin'),
        actions: [
          if (onOpenNotifications != null)
            IconButton(
              tooltip: 'Notifikasi',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onOpenNotifications,
              icon: unreadCount > 0
                  ? Badge(
                      label: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                      ),
                      child: const Icon(Icons.notifications_outlined),
                    )
                  : const Icon(Icons.notifications_outlined),
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.screenMargin),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                  border: Border.all(color: roleColor),
                ),
                child: Text(
                  roleLabel,
                  style: AppTypography.caption.copyWith(
                    color: roleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: ListView(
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
                  radius: 24,
                  backgroundColor: AppColors.surfaceBotanicalTint,
                  child: Text(
                    _initials(user.name),
                    style: AppTypography.cardTitle.copyWith(color: roleColor),
                  ),
                ),
                const SizedBox(width: AppSpacing.smMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name, style: AppTypography.cardTitle),
                      const SizedBox(height: 2),
                      Text(user.email, style: AppTypography.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (dashboardSection != null) ...[
            const SizedBox(height: AppSpacing.md),
            dashboardSection!,
          ],
          const SizedBox(height: AppSpacing.md),
          const Text('Operasional Harian', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.sm),
          _MenuSectionCard(
            items: _staffModules,
            currentPath: currentPath,
            onSelect: onSelectModule,
          ),
          if (isOwner) ...[
            const SizedBox(height: AppSpacing.md),
            const Text('Manajemen Pemilik', style: AppTypography.cardTitle),
            const SizedBox(height: AppSpacing.sm),
            _MenuSectionCard(
              items: _ownerModules,
              currentPath: currentPath,
              onSelect: onSelectModule,
            ),
          ],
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
            child: Column(
              children: [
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
                  leading: const Icon(Icons.logout, color: AppColors.stateDanger),
                  title: Text(
                    'Keluar',
                    style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                  ),
                  onTap: onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuSectionCard extends StatelessWidget {
  const _MenuSectionCard({
    required this.items,
    required this.currentPath,
    required this.onSelect,
  });

  final List<_AdminMenuItem> items;
  final String currentPath;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.borderSubtle),
            ListTile(
              minTileHeight: AppSpacing.minTapTarget,
              selected: currentPath == items[i].path,
              selectedColor: AppColors.brandSecondary,
              leading: Icon(items[i].icon, size: 20),
              title: Text(items[i].label, style: AppTypography.body),
              trailing: const Icon(Icons.chevron_right, color: AppColors.inkSecondary),
              onTap: () => onSelect(items[i].path),
            ),
          ],
        ],
      ),
    );
  }
}
