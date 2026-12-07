import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_status_badge.dart';

class OwnerCancellationCard extends StatelessWidget {
  const OwnerCancellationCard({
    required this.order,
    required this.isBusy,
    required this.onApprove,
    required this.onReject,
    required this.onMarkRefundCompleted,
    super.key,
  });

  final OrderSummary order;
  final bool isBusy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onMarkRefundCompleted;

  @override
  Widget build(BuildContext context) {
    final customerName = order.customer?.name ?? 'Pelanggan #${order.userId}';
    final customerContact =
        (order.customer?.phone?.trim().isNotEmpty ?? false)
            ? order.customer!.phone!
            : (order.customer?.email ?? '');
    final refundLabel = OrderStatusHelper.refundLabel(order.refundStatus);
    final isPendingDecision = order.status == 'cancel_requested';
    final isPendingRefund = order.status == 'cancelled' &&
        order.paymentStatus == 'paid' &&
        order.refundStatus == 'pending';

    return Material(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.orderCode,
                    style: AppTypography.tabularMeta.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                OrderStatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '$customerName${customerContact.isNotEmpty ? ' • $customerContact' : ''}',
              style: AppTypography.body.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Diajukan: ${OrderStatusHelper.formatShortDate(order.cancellationRequestedAt ?? order.createdAt)}',
              style: AppTypography.caption.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const Divider(height: AppSpacing.lg, color: AppColors.borderSubtle),
            if (order.items.isNotEmpty) ...[
              Text(
                '${order.items.first.productName} (${order.items.first.quantity}x)${order.items.length > 1 ? ' +${order.items.length - 1} produk lain' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontSize: 14),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total Lunas', style: AppTypography.caption),
                Text(
                  formatRupiah(order.totalAmount),
                  style: AppTypography.price,
                ),
              ],
            ),
            if (order.cancellationReason != null &&
                order.cancellationReason!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWarmPaper,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Text(
                  'Alasan: "${order.cancellationReason}"',
                  style: AppTypography.body.copyWith(
                    fontSize: 13,
                    color: AppColors.inkPrimary,
                  ),
                ),
              ),
            ],
            if (refundLabel != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Status Dana: $refundLabel',
                style: AppTypography.caption.copyWith(
                  color: order.refundStatus == 'completed'
                      ? AppColors.stateSuccess
                      : AppColors.stateWarning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (isPendingDecision) ...[
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: isBusy ? null : onApprove,
                child: isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Setujui & Pulihkan Stok'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: isBusy ? null : onReject,
                child: const Text('Tolak Ajuan'),
              ),
            ],
            if (isPendingRefund) ...[
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: isBusy ? null : onMarkRefundCompleted,
                child: isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Tandai Refund Selesai'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
