import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_status_badge.dart';

class CustomerOrderCard extends StatelessWidget {
  const CustomerOrderCard({
    required this.order,
    required this.isBusy,
    required this.onTapDetail,
    this.onPayNow,
    this.onCancelOrder,
    this.onConfirmReceived,
    this.onBuyAgain,
    super.key,
  });

  final OrderSummary order;
  final bool isBusy;
  final VoidCallback onTapDetail;
  final VoidCallback? onPayNow;
  final VoidCallback? onCancelOrder;
  final VoidCallback? onConfirmReceived;
  final VoidCallback? onBuyAgain;

  @override
  Widget build(BuildContext context) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final extraItemsCount =
        order.items.length > 1 ? order.items.length - 1 : 0;
    final refundText = OrderStatusHelper.refundLabel(order.refundStatus);

    return Material(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        onTap: onTapDetail,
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
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  OrderStatusBadge(status: order.status),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${OrderStatusHelper.fulfillmentLabel(order.fulfillmentMethod)} • ${OrderStatusHelper.formatShortDate(order.createdAt)}',
                style: AppTypography.caption.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Divider(height: AppSpacing.lg, color: AppColors.borderSubtle),
              if (firstItem != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            firstItem.productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardTitle.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${firstItem.quantity}x ${formatRupiah(firstItem.unitPrice)}${extraItemsCount > 0 ? ' • +$extraItemsCount produk lainnya' : ''}',
                            style: AppTypography.tabularMeta.copyWith(
                              fontSize: 13,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              if (order.trackingNumber != null &&
                  order.trackingNumber!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Resi: ${order.trackingNumber}',
                  style: AppTypography.tabularMeta.copyWith(
                    fontSize: 13,
                    color: AppColors.brandSecondary,
                  ),
                ),
              ],
              if (refundText != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Status Dana: $refundText',
                  style: AppTypography.caption.copyWith(
                    color: order.refundStatus == 'completed'
                        ? AppColors.stateSuccess
                        : AppColors.stateWarning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.smMd),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Belanja', style: AppTypography.caption),
                        Text(
                          formatRupiah(order.totalAmount),
                          style: AppTypography.price,
                        ),
                      ],
                    ),
                  ),
                  if (order.status == 'processing' &&
                      order.paymentStatus == 'paid' &&
                      onCancelOrder != null)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      onPressed: isBusy ? null : onCancelOrder,
                      child: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Ajukan Batal'),
                    ),
                  if ((order.status == 'shipped' ||
                          order.status == 'ready_for_pickup') &&
                      onConfirmReceived != null)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      onPressed: isBusy ? null : onConfirmReceived,
                      child: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Pesanan Diterima'),
                    ),
                  if (order.status == 'completed' && onBuyAgain != null)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      onPressed: isBusy ? null : onBuyAgain,
                      child: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Beli Lagi'),
                    ),
                ],
              ),
              if (order.status == 'pending_payment' &&
                  (onPayNow != null || onCancelOrder != null)) ...[
                const SizedBox(height: AppSpacing.smMd),
                Row(
                  children: [
                    if (onCancelOrder != null)
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.smMd,
                            ),
                          ),
                          onPressed: isBusy ? null : onCancelOrder,
                          child: const Text('Batalkan'),
                        ),
                      ),
                    if (onCancelOrder != null && onPayNow != null)
                      const SizedBox(width: AppSpacing.sm),
                    if (onPayNow != null)
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.smMd,
                            ),
                          ),
                          onPressed: isBusy ? null : onPayNow,
                          child: const Text('Bayar Sekarang'),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
