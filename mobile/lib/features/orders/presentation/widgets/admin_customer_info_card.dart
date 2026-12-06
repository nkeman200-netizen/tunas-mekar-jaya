import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

class AdminCustomerInfoCard extends StatelessWidget {
  const AdminCustomerInfoCard({required this.customer, super.key});

  final OrderCustomerSummary customer;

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
          Text('Informasi Pelanggan', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            customer.name,
            style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            customer.email,
            style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
          ),
          if (customer.phone != null && customer.phone!.trim().isNotEmpty)
            Text(
              customer.phone!,
              style: AppTypography.tabularMeta.copyWith(
                fontSize: 13,
                color: AppColors.inkSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
