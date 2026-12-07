import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

class OrderDetailItemsAndCostSection extends StatelessWidget {
  const OrderDetailItemsAndCostSection({
    required this.order,
    this.onWriteReview,
    super.key,
  });

  final OrderSummary order;
  final Future<void> Function(OrderItemSummary item)? onWriteReview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Daftar Produk', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.smMd),
          for (final item in order.items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: AppTypography.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${item.quantity}x ${formatRupiah(item.unitPrice)} • ${item.weightGrams}g',
                        style: AppTypography.tabularMeta.copyWith(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatRupiah(item.lineSubtotal),
                  style: AppTypography.tabularMeta,
                ),
              ],
            ),
            if (order.status == 'completed') ...[
              const SizedBox(height: AppSpacing.xs),
              if (item.review != null)
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: AppColors.stateWarning,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Sudah Diulas • ${item.review!.rating}',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.stateSuccess,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              else if (onWriteReview != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    key: Key('order_item_write_review_${item.id}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: () => onWriteReview!(item),
                    child: const Text('Tulis Ulasan'),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
          const Divider(height: AppSpacing.md, color: AppColors.borderSubtle),
          _CostLine(label: 'Subtotal Produk', value: formatRupiah(order.subtotal)),
          _CostLine(
            label: 'Ongkos Kirim',
            value: formatRupiah(order.shippingCost),
          ),
          _CostLine(
            label: 'Kemasan Protektif',
            value: formatRupiah(order.protectivePackagingFee),
          ),
          if (order.discountAmount > 0)
            _CostLine(
              label: 'Diskon Voucher',
              value: '-${formatRupiah(order.discountAmount)}',
              valueColor: AppColors.stateSuccess,
            ),
          const Divider(height: AppSpacing.md, color: AppColors.borderSubtle),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total Pembayaran', style: AppTypography.cardTitle),
              Text(formatRupiah(order.totalAmount), style: AppTypography.price),
            ],
          ),
        ],
      ),
    );
  }
}

class _CostLine extends StatelessWidget {
  const _CostLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
          ),
          Text(
            value,
            style: AppTypography.tabularMeta.copyWith(
              color: valueColor ?? AppColors.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
