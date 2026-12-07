import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

class NotificationItemCard extends StatelessWidget {
  const NotificationItemCard({
    required this.item,
    required this.onTap,
    this.isBusy = false,
    super.key,
  });

  final NotificationItem item;
  final VoidCallback onTap;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final badgeSpec = _resolveVisualSpec(item.type);
    final bgColor =
        item.isRead ? AppColors.surfaceCard : AppColors.surfaceBotanicalTint;
    final formattedDate = formatNotificationTimestamp(item.createdAt);

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isBusy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Icon(
                  badgeSpec.icon,
                  size: 20,
                  color: badgeSpec.color,
                ),
              ),
              const SizedBox(width: AppSpacing.smMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: AppTypography.cardTitle.copyWith(
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Semantics(
                              label: 'Belum dibaca',
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.brandSecondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.body,
                      style: AppTypography.body.copyWith(
                        color: AppColors.inkSecondary,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        if (item.data?.orderCode != null) ...[
                          Flexible(
                            child: Text(
                              item.data!.orderCode!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: AppColors.brandSecondary,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Expanded(
                          child: Text(
                            formattedDate,
                            style: AppTypography.caption.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isBusy)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else if ((item.orderId ?? item.data?.parsedOrderId) !=
                            null)
                          const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: AppColors.inkSecondary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _NotifVisualSpec _resolveVisualSpec(String type) {
    return switch (type) {
      'payment_paid' ||
      'order_completed' ||
      'refund_completed' =>
        const _NotifVisualSpec(
          icon: Icons.check_circle_outline,
          color: AppColors.stateSuccess,
        ),
      'payment_failed' ||
      'order_expired' ||
      'order_cancelled' ||
      'cancellation_rejected' =>
        const _NotifVisualSpec(
          icon: Icons.cancel_outlined,
          color: AppColors.stateDanger,
        ),
      'cancellation_requested' ||
      'cancellation_approved' ||
      'late_payment_refund_pending' =>
        const _NotifVisualSpec(
          icon: Icons.assignment_return_outlined,
          color: AppColors.stateWarning,
        ),
      'order_shipped' => const _NotifVisualSpec(
          icon: Icons.local_shipping_outlined,
          color: AppColors.brandSecondary,
        ),
      'order_ready_for_pickup' => const _NotifVisualSpec(
          icon: Icons.storefront_outlined,
          color: AppColors.brandSecondary,
        ),
      _ => const _NotifVisualSpec(
          icon: Icons.notifications_outlined,
          color: AppColors.inkPrimary,
        ),
    };
  }
}

class _NotifVisualSpec {
  const _NotifVisualSpec({required this.icon, required this.color});

  final IconData icon;
  final Color color;
}

String formatNotificationTimestamp(DateTime? utcTime) {
  if (utcTime == null) {
    return '-';
  }
  final local = utcTime.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final dd = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$dd ${months[local.month - 1]} ${local.year} • $hh:$mm';
}
