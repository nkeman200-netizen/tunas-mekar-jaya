import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_status_badge.dart';

class AdminOrderCard extends StatelessWidget {
  const AdminOrderCard({
    required this.order,
    required this.onTapDetail,
    super.key,
  });

  final OrderSummary order;
  final VoidCallback onTapDetail;

  @override
  Widget build(BuildContext context) {
    final customerName = order.customer?.name ??
        order.shippingAddress?.recipientName ??
        'Pelanggan';

    return Material(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        onTap: onTapDetail,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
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
                const SizedBox(height: AppSpacing.sm),
                Text(
                  customerName,
                  style: AppTypography.cardTitle.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  _buildCourierLine(),
                  style: AppTypography.tabularMeta.copyWith(
                    fontSize: 13,
                    color: AppColors.inkSecondary,
                  ),
                ),
                if (order.trackingNumber != null &&
                    order.trackingNumber!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Resi: ${order.trackingNumber}',
                    style: AppTypography.tabularMeta.copyWith(
                      fontSize: 13,
                      color: AppColors.brandSecondary,
                    ),
                  ),
                ],
                const Divider(
                  height: AppSpacing.md,
                  color: AppColors.borderSubtle,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      OrderStatusHelper.formatShortDate(order.createdAt),
                      style: AppTypography.caption.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      formatRupiah(order.totalAmount),
                      style: AppTypography.price,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildCourierLine() {
    final method = OrderStatusHelper.fulfillmentLabel(order.fulfillmentMethod);
    final totalQty = order.items.fold<int>(0, (sum, e) => sum + e.quantity);
    final courier = order.courierName?.trim() ?? '';
    final service = order.courierService?.trim() ?? '';
    if (courier.isEmpty) {
      return '$method • $totalQty unit';
    }
    final detail = service.isEmpty
        ? courier.toUpperCase()
        : '${courier.toUpperCase()} $service';
    return '$method ($detail) • $totalQty unit';
  }
}
