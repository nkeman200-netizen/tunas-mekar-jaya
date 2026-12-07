import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_route_resolver.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_state.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/widgets/notification_item_card.dart';

class NotificationsInboxPage extends StatefulWidget {
  const NotificationsInboxPage({
    required this.userRole,
    required this.onBack,
    required this.onNavigateToTarget,
    super.key,
  });

  final AuthUserRole userRole;
  final VoidCallback onBack;
  final ValueChanged<String> onNavigateToTarget;

  @override
  State<NotificationsInboxPage> createState() => _NotificationsInboxPageState();
}

class _NotificationsInboxPageState extends State<NotificationsInboxPage> {
  bool _isNavigatingTap = false;

  Future<void> _handleTapItem(NotificationItem item) async {
    if (_isNavigatingTap) {
      return;
    }
    _isNavigatingTap = true;
    try {
      final cubit = context.read<NotificationsInboxCubit>();
      final targetRoute = resolveNotificationTargetRoute(
        role: widget.userRole,
        item: item,
      );

      if (!item.isRead) {
        await cubit.markAsRead(item.id);
        if (!mounted) {
          return;
        }
      }

      final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
      if (mounted && targetRoute != null && isCurrentRoute) {
        widget.onNavigateToTarget(targetRoute);
      }
    } finally {
      _isNavigatingTap = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Notifikasi'),
        actions: [
          BlocBuilder<NotificationsInboxCubit, NotificationsInboxState>(
            buildWhen: (prev, curr) =>
                prev.unreadCount != curr.unreadCount ||
                prev.isMarkingAll != curr.isMarkingAll,
            builder: (context, state) {
              final canMarkAll = state.unreadCount > 0 && !state.isMarkingAll;
              return TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(88, 44),
                  foregroundColor: AppColors.brandSecondary,
                ),
                onPressed: canMarkAll
                    ? () => context.read<NotificationsInboxCubit>().markAllRead()
                    : null,
                child: state.isMarkingAll
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Tandai Semua'),
              );
            },
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<NotificationsInboxCubit, NotificationsInboxState>(
        listenWhen: (prev, curr) =>
            prev.actionFailure != curr.actionFailure &&
            curr.actionFailure != null,
        listener: (context, state) {
          final msg = state.actionFailure?.message;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg)),
            );
            context.read<NotificationsInboxCubit>().clearActionFailure();
          }
        },
        builder: (context, state) {
          return Column(
            children: [
              _FilterChipRow(
                selectedTab: state.tab,
                onSelect: (tab) =>
                    context.read<NotificationsInboxCubit>().switchTab(tab),
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, NotificationsInboxState state) {
    if (state.isLoading && state.items.isEmpty) {
      return const _NotificationsSkeletonList();
    }

    if (state.failure != null && state.items.isEmpty) {
      return _InboxStatePlaceholder(
        icon: Icons.error_outline,
        iconColor: AppColors.stateDanger,
        title: 'Gagal Memuat Notifikasi',
        subtitle: state.failure!.message,
        actionLabel: 'Coba Lagi',
        onAction: () =>
            context.read<NotificationsInboxCubit>().loadNotifications(),
      );
    }

    if (state.items.isEmpty) {
      final isUnreadTab = state.tab == NotificationInboxTab.unread;
      return _InboxStatePlaceholder(
        icon: Icons.notifications_none_outlined,
        iconColor: AppColors.inkSecondary,
        title: isUnreadTab
            ? 'Semua Notifikasi Sudah Dibaca'
            : 'Belum Ada Notifikasi',
        subtitle: isUnreadTab
            ? 'Tidak ada pembaruan baru yang belum dibaca saat ini.'
            : 'Pembaruan pembayaran, pengiriman, dan pembatalan akan muncul di sini.',
        actionLabel: isUnreadTab ? 'Lihat Semua Notifikasi' : 'Muat Ulang',
        onAction: () => isUnreadTab
            ? context
                .read<NotificationsInboxCubit>()
                .switchTab(NotificationInboxTab.all)
            : context.read<NotificationsInboxCubit>().refresh(),
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<NotificationsInboxCubit>().refresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return _LoadMoreButton(
              isLoadingMore: state.isLoadingMore,
              onPressed: () =>
                  context.read<NotificationsInboxCubit>().loadMore(),
            );
          }
          final item = state.items[index];
          return NotificationItemCard(
            item: item,
            isBusy: state.markingIds.contains(item.id),
            onTap: () => _handleTapItem(item),
          );
        },
      ),
    );
  }
}

class _FilterChipRow extends StatelessWidget {
  const _FilterChipRow({
    required this.selectedTab,
    required this.onSelect,
  });

  final NotificationInboxTab selectedTab;
  final ValueChanged<NotificationInboxTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.canvasBg,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.smMd,
      ),
      child: Wrap(
        spacing: AppSpacing.sm,
        children: NotificationInboxTab.values.map((tab) {
          final isSelected = tab == selectedTab;
          return ChoiceChip(
            label: Text(tab.label),
            selected: isSelected,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => onSelect(tab),
            selectedColor: AppColors.brandPrimary,
            backgroundColor: AppColors.surfaceWarmPaper,
            labelStyle: AppTypography.caption.copyWith(
              color: isSelected ? AppColors.canvasBg : AppColors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
              side: BorderSide(
                color:
                    isSelected ? AppColors.brandPrimary : AppColors.borderSubtle,
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _NotificationsSkeletonList extends StatelessWidget {
  const _NotificationsSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      itemCount: 5,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
      itemBuilder: (_, _) => Container(
        height: 92,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceWarmPaper,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          border: Border.all(color: AppColors.borderSubtle),
        ),
      ),
    );
  }
}

class _InboxStatePlaceholder extends StatelessWidget {
  const _InboxStatePlaceholder({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: AppTypography.sectionHeader,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle,
              style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(140, AppSpacing.minTapTarget),
              ),
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({
    required this.isLoadingMore,
    required this.onPressed,
  });

  final bool isLoadingMore;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(160, AppSpacing.minTapTarget),
          ),
          onPressed: isLoadingMore ? null : onPressed,
          child: isLoadingMore
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Muat Lebih Banyak'),
        ),
      ),
    );
  }
}
