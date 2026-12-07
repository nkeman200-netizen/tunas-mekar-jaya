import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_state.dart';

class CheckoutSummaryCard extends StatelessWidget {
  const CheckoutSummaryCard({
    required this.state,
    super.key,
  });

  final CheckoutState state;

  @override
  Widget build(BuildContext context) {
    final isPickup = state.fulfillmentMethod == FulfillmentMethod.pickup;
    final packagingValueText = isPickup
        ? formatRupiah(0)
        : (state.isProtectiveFeeKnown
            ? formatRupiah(state.protectivePackagingFee)
            : 'Menunggu ongkir');

    final shippingValueText = isPickup
        ? formatRupiah(0)
        : (state.selectedRate != null
            ? formatRupiah(state.shippingCost)
            : 'Menunggu kurir');

    final totalValueText = isPickup || state.isProtectiveFeeKnown
        ? formatRupiah(state.totalAmount)
        : 'Menunggu ongkir';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rincian Pembayaran', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.smMd),
          _SummaryRow(
            label: 'Subtotal Produk',
            value: formatRupiah(state.subtotal),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: isPickup ? 'Ongkos Kirim (Ambil di Toko)' : 'Ongkos Kirim',
            value: shippingValueText,
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: isPickup
                ? 'Biaya Kemasan Protektif (Ambil di Toko)'
                : 'Biaya Kemasan Protektif (${state.args.protectiveUnitCount} tanaman)',
            value: packagingValueText,
          ),
          if (state.discountAmount > 0 && state.appliedVoucher != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _SummaryRow(
              label: 'Diskon Voucher (${state.appliedVoucher!.voucher.code})',
              value: '-${formatRupiah(state.discountAmount)}',
              valueColor: AppColors.stateSuccess,
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.smMd),
            child: Divider(height: 1, color: AppColors.borderSubtle),
          ),
          _SummaryRow(
            label: 'Total Tagihan',
            value: totalValueText,
            emphasize: true,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool emphasize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize
                ? AppTypography.cardTitle
                : AppTypography.body.copyWith(color: AppColors.inkSecondary),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value,
          style: emphasize
              ? AppTypography.price.copyWith(fontSize: 16, color: valueColor)
              : AppTypography.price.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: valueColor,
                ),
        ),
      ],
    );
  }
}
