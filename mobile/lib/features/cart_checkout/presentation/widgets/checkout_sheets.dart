import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

Future<void> showAddressPickerSheet({
  required BuildContext context,
  required List<UserAddress> addresses,
  required UserAddress? selectedAddress,
  required ValueChanged<UserAddress> onSelect,
  required VoidCallback onAddAddress,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusModal),
      ),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pilih Alamat Pengiriman', style: AppTypography.sectionHeader),
              const SizedBox(height: AppSpacing.smMd),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: addresses.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, index) {
                    final addr = addresses[index];
                    final isSelected = selectedAddress?.id == addr.id;
                    return InkWell(
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        onSelect(addr);
                      },
                      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.smMd),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.surfaceBotanicalTint
                              : AppColors.surfaceCard,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusCard),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.brandSecondary
                                : AppColors.borderSubtle,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${addr.label ?? 'Alamat'} • ${addr.recipientName}',
                                    style: AppTypography.cardTitle
                                        .copyWith(fontSize: 14),
                                  ),
                                ),
                                if (addr.isDefault)
                                  Text(
                                    'Utama',
                                    style: AppTypography.caption.copyWith(
                                      color: AppColors.stateSuccess,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(addr.recipientPhone, style: AppTypography.caption),
                            const SizedBox(height: 4),
                            Text(
                              '${addr.fullAddress}, ${addr.regionSummary}',
                              style: AppTypography.body.copyWith(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  onAddAddress();
                },
                icon: const Icon(Icons.add),
                label: const Text('Tambah Alamat Baru'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showCourierPickerSheet({
  required BuildContext context,
  required List<ShippingRateOption> rates,
  required ShippingRateOption? selectedRate,
  required ValueChanged<ShippingRateOption> onSelect,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusModal),
      ),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pilih Layanan Kurir', style: AppTypography.sectionHeader),
              const SizedBox(height: AppSpacing.smMd),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: rates.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, index) {
                    final rate = rates[index];
                    final isSelected = selectedRate?.courierCode == rate.courierCode &&
                        selectedRate?.service == rate.service;
                    return InkWell(
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        onSelect(rate);
                      },
                      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.smMd),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.surfaceBotanicalTint
                              : AppColors.surfaceCard,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusCard),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.brandSecondary
                                : AppColors.borderSubtle,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rate.courierName} - ${rate.service}',
                                    style: AppTypography.cardTitle
                                        .copyWith(fontSize: 14),
                                  ),
                                  if (rate.description.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      rate.description,
                                      style: AppTypography.caption,
                                    ),
                                  ],
                                  if (rate.etd.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Estimasi: ${rate.etd}',
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Text(
                              formatRupiah(rate.cost),
                              style: AppTypography.price.copyWith(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
