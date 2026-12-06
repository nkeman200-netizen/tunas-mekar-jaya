import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

class OrderCreatedPage extends StatelessWidget {
  const OrderCreatedPage({
    required this.order,
    required this.onViewOrders,
    required this.onBackHome,
    super.key,
  });

  final OrderSummary order;
  final VoidCallback onViewOrders;
  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    final isPickup = order.fulfillmentMethod == FulfillmentMethod.pickup.apiValue;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Pesanan Dibuat'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: AppColors.stateSuccess,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Stok Tanaman Berhasil Dikunci',
                            style: AppTypography.cardTitle.copyWith(
                              color: AppColors.stateSuccess,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Kode Pesanan: ${order.orderCode}',
                      style: AppTypography.price.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total Tagihan: ${formatRupiah(order.totalAmount)}',
                      style: AppTypography.price.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      isPickup
                          ? 'Metode: Ambil di Toko (Rp0 ongkir & kemasan).'
                          : 'Kurir: ${order.courierName ?? ''} ${order.courierService ?? ''}',
                      style: AppTypography.body.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Selesaikan pembayaran dalam batas waktu 1 jam agar stok tidak otomatis dilepas kembali.',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.stateWarning,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              ElevatedButton(
                key: const Key('order_created_view_orders_btn'),
                onPressed: onViewOrders,
                child: const Text('Lihat Pesanan Saya'),
              ),
              const SizedBox(height: AppSpacing.smMd),
              OutlinedButton(
                key: const Key('order_created_home_btn'),
                onPressed: onBackHome,
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
