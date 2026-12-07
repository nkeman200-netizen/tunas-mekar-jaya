import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_status_badge.dart';

export 'order_detail_cost_section.dart';

class OrderDetailStatusSection extends StatelessWidget {
  const OrderDetailStatusSection({
    required this.order,
    this.isAdminView = false,
    super.key,
  });

  final OrderSummary order;
  final bool isAdminView;

  @override
  Widget build(BuildContext context) {
    final refundText = OrderStatusHelper.refundLabel(order.refundStatus);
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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nomor Pesanan', style: AppTypography.caption),
                    const SizedBox(height: 2),
                    Text(
                      order.orderCode,
                      style: AppTypography.tabularMeta.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Dibuat: ${OrderStatusHelper.formatShortDate(order.createdAt)}',
            style: AppTypography.caption.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (order.status == 'cancel_requested') ...[
            const SizedBox(height: AppSpacing.smMd),
            Container(
              padding: const EdgeInsets.all(AppSpacing.smMd),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarmPaper,
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                border: Border.all(color: AppColors.stateWarning),
              ),
              child: Text(
                isAdminView
                    ? 'Pesanan memiliki pengajuan pembatalan dan menunggu keputusan Owner.${order.cancellationReason != null ? ' Alasan: "${order.cancellationReason}"' : ''}'
                    : 'Pengajuan pembatalan sedang ditinjau oleh Owner Toko.${order.cancellationReason != null ? ' Alasan: "${order.cancellationReason}"' : ''}',
                style: AppTypography.body.copyWith(
                  color: AppColors.stateWarning,
                  fontSize: 13,
                ),
              ),
            ),
          ],
          if (order.status == 'cancelled' &&
              (order.cancellationReason != null ||
                  order.cancellationReviewedAt != null)) ...[
            const SizedBox(height: AppSpacing.smMd),
            Container(
              padding: const EdgeInsets.all(AppSpacing.smMd),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarmPaper,
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (order.cancellationReason != null)
                    Text(
                      'Alasan Pembatalan: ${order.cancellationReason}',
                      style: AppTypography.body.copyWith(fontSize: 13),
                    ),
                  if (order.cancellationReviewedAt != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Disetujui Owner: ${OrderStatusHelper.formatShortDate(order.cancellationReviewedAt)}',
                      style: AppTypography.caption.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (order.status == 'processing' &&
              order.cancellationReviewedAt != null) ...[
            const SizedBox(height: AppSpacing.smMd),
            Container(
              padding: const EdgeInsets.all(AppSpacing.smMd),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarmPaper,
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Text(
                'Pengajuan batal sebelumnya ditolak Owner pada ${OrderStatusHelper.formatShortDate(order.cancellationReviewedAt)}. Pesanan tetap dilanjutkan.',
                style: AppTypography.caption.copyWith(
                  color: AppColors.inkSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (refundText != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Status Pengembalian Dana: $refundText',
              style: AppTypography.body.copyWith(
                color: order.refundStatus == 'completed'
                    ? AppColors.stateSuccess
                    : AppColors.stateWarning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class OrderDetailShippingSection extends StatelessWidget {
  const OrderDetailShippingSection({required this.order, super.key});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final addr = order.shippingAddress;
    final hasTracking =
        order.trackingNumber != null && order.trackingNumber!.trim().isNotEmpty;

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
          Text(
            order.fulfillmentMethod == 'pickup'
                ? 'Pengambilan di Toko'
                : 'Pengiriman Ekspedisi',
            style: AppTypography.cardTitle,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (order.fulfillmentMethod == 'pickup')
            Text(
              'Pesanan diambil langsung di kios Tunas Mekar Jaya sesuai jam operasional toko.',
              style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
            )
          else ...[
            if (order.courierName != null)
              Text(
                '${order.courierName!.toUpperCase()}${order.courierService != null && order.courierService!.trim().isNotEmpty ? ' — ${order.courierService}' : ''}${order.courierEtd != null ? ' (${order.courierEtd})' : ''}',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
              ),
            if (hasTracking) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.smMd,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWarmPaper,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Nomor Resi', style: AppTypography.caption),
                          Text(
                            order.trackingNumber!,
                            style: AppTypography.tabularMeta.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: order.trackingNumber!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Nomor resi disalin ke clipboard.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_outlined, size: 18),
                      label: const Text('Salin'),
                    ),
                  ],
                ),
              ),
            ],
            if (addr != null) ...[
              const SizedBox(height: AppSpacing.smMd),
              Text(
                '${addr.recipientName} (${addr.recipientPhone})',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '${addr.fullAddress}${addr.regionLine.isNotEmpty ? ', ${addr.regionLine}' : ''}',
                style: AppTypography.body.copyWith(
                  color: AppColors.inkSecondary,
                ),
              ),
            ],
          ],
          if (order.handlingNotes != null &&
              order.handlingNotes!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Catatan: ${order.handlingNotes}',
              style: AppTypography.caption.copyWith(color: AppColors.inkPrimary),
            ),
          ],
        ],
      ),
    );
  }
}
