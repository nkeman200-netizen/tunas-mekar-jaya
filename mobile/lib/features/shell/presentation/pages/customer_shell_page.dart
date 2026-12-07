import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/guest_prompt_view.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';

/// Shell Etalase 4 Tab (Beranda | Favorit | Pesanan | Akun) + Banner Offline Opsi B.
class CustomerShellPage extends StatelessWidget {
  const CustomerShellPage({
    required this.currentIndex,
    required this.onSelectTab,
    required this.onOpenCart,
    required this.onOpenNotifications,
    required this.onLogin,
    required this.onRegister,
    required this.onChangePassword,
    required this.child,
    this.onOpenHelp,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenCart;
  final VoidCallback onOpenNotifications;
  final ValueChanged<String> onLogin;
  final ValueChanged<String> onRegister;
  final VoidCallback onChangePassword;
  final VoidCallback? onOpenHelp;
  final Widget child;

  static const List<String> _tabTitles = [
    'Beranda',
    'Favorit',
    'Pesanan',
    'Akun',
  ];

  static const List<String> _tabPaths = [
    AppRoutes.home,
    AppRoutes.favorites,
    AppRoutes.orders,
    AppRoutes.account,
  ];

  @override
  Widget build(BuildContext context) {
    final sessionState = context.watch<AuthSessionCubit>().state;
    final safeIndex = currentIndex.clamp(0, 3);
    final currentPath = _tabPaths[safeIndex];
    final isOffline = sessionState is AuthSessionGuest && sessionState.isOffline;
    final isRetrying =
        sessionState is AuthSessionGuest && sessionState.isRetryingOffline;
    final cartBadgeCount = _resolveCartBadgeCount(context, sessionState);
    final unreadNotifCount = _resolveUnreadNotifCount(context, sessionState);

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabTitles[safeIndex]),
        actions: [
          IconButton(
            tooltip: 'Keranjang',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onOpenCart,
            icon: cartBadgeCount > 0
                ? Badge(
                    label: Text(
                      cartBadgeCount > 99 ? '99+' : '$cartBadgeCount',
                    ),
                    child: const Icon(Icons.shopping_bag_outlined),
                  )
                : const Icon(Icons.shopping_bag_outlined),
          ),
          IconButton(
            tooltip: 'Notifikasi',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onOpenNotifications,
            icon: unreadNotifCount > 0
                ? Badge(
                    label: Text(
                      unreadNotifCount > 99 ? '99+' : '$unreadNotifCount',
                    ),
                    child: const Icon(Icons.notifications_outlined),
                  )
                : const Icon(Icons.notifications_outlined),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: Column(
        children: [
          if (isOffline)
            _OfflineRetryBanner(
              isRetrying: isRetrying,
              onRetry: () => context.read<AuthSessionCubit>().retryBootstrap(),
            ),
          Expanded(
            child: _buildBody(context, sessionState, safeIndex, currentPath),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: onSelectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite),
              label: 'Favorit',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Pesanan',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Akun',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AuthSessionState sessionState,
    int safeIndex,
    String currentPath,
  ) {
    if (sessionState is AuthSessionGuest && safeIndex > 0) {
      return _buildGuestPrompt(safeIndex, currentPath);
    }

    return child;
  }

  Widget _buildGuestPrompt(int index, String currentPath) {
    return switch (index) {
      1 => GuestPromptView(
          icon: Icons.favorite_border,
          title: 'Simpan Tanaman Favoritmu',
          subtitle: 'Masuk untuk menyimpan daftar tanaman incaranmu di sini.',
          onLogin: () => onLogin(currentPath),
          onRegister: () => onRegister(currentPath),
        ),
      2 => GuestPromptView(
          icon: Icons.receipt_long_outlined,
          title: 'Pantau Pesananmu di Sini',
          subtitle:
              'Masuk untuk melihat status pembayaran, pengiriman, dan riwayat belanja.',
          onLogin: () => onLogin(currentPath),
          onRegister: () => onRegister(currentPath),
        ),
      _ => GuestPromptView(
          icon: Icons.person_outline,
          title: 'Masuk ke Tunas Mekar Jaya',
          subtitle: 'Masuk atau buat akun untuk mulai memesan tanaman hias.',
          onLogin: () => onLogin(currentPath),
          onRegister: () => onRegister(currentPath),
          secondaryActionLabel: onOpenHelp != null ? 'Pusat Bantuan (FAQ & WhatsApp)' : null,
          onSecondaryAction: onOpenHelp,
        ),
    };
  }

  int _resolveCartBadgeCount(
    BuildContext context,
    AuthSessionState sessionState,
  ) {
    if (sessionState is! AuthSessionAuthenticated ||
        sessionState.user.role != AuthUserRole.customer) {
      return 0;
    }
    try {
      return context.select<CartCubit, int>(
        (cubit) => cubit.state.totalBadgeQuantity,
      );
    } catch (_) {
      return 0;
    }
  }

  int _resolveUnreadNotifCount(
    BuildContext context,
    AuthSessionState sessionState,
  ) {
    if (sessionState is! AuthSessionAuthenticated) {
      return 0;
    }
    try {
      return context.select<UnreadNotificationsCubit, int>(
        (cubit) => cubit.state.unreadCount,
      );
    } catch (_) {
      return 0;
    }
  }
}

class _OfflineRetryBanner extends StatelessWidget {
  const _OfflineRetryBanner({
    required this.isRetrying,
    required this.onRetry,
  });

  final bool isRetrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_outlined,
            size: 18,
            color: AppColors.stateWarning,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Tidak ada koneksi internet',
              style: AppTypography.caption.copyWith(
                color: AppColors.stateWarning,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: isRetrying ? null : onRetry,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.stateWarning,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.smMd),
            ),
            child: Text(isRetrying ? 'Memeriksa...' : 'Coba Lagi'),
          ),
        ],
      ),
    );
  }
}
