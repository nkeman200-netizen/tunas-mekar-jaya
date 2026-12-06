import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

class AddressCard extends StatelessWidget {
  const AddressCard({
    required this.address,
    required this.isMutating,
    required this.onEdit,
    required this.onDelete,
    this.actionsLocked = false,
    this.onSetDefault,
    super.key,
  });

  final UserAddress address;
  final bool isMutating;
  final bool actionsLocked;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onSetDefault;

  @override
  Widget build(BuildContext context) {
    final titleText = (address.label != null && address.label!.trim().isNotEmpty)
        ? '${address.label} · ${address.recipientName}'
        : address.recipientName;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: address.isDefault ? AppColors.stateSuccess : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titleText, style: AppTypography.cardTitle),
              ),
              if (address.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBotanicalTint,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                    border: Border.all(color: AppColors.stateSuccess),
                  ),
                  child: Text(
                    'Utama',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.stateSuccess,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            address.recipientPhone,
            style: AppTypography.tabularMeta.copyWith(color: AppColors.inkSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(address.fullAddress, style: AppTypography.body),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              address.regionSummary,
              if (address.postalCode != null && address.postalCode!.isNotEmpty)
                address.postalCode!,
            ].join(' · '),
            style: AppTypography.caption,
          ),
          if (address.handlingNotes != null && address.handlingNotes!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceBotanicalTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
              ),
              child: Text(
                'Catatan: ${address.handlingNotes}',
                style: AppTypography.caption.copyWith(color: AppColors.inkPrimary),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.smMd),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (!address.isDefault && onSetDefault != null)
                OutlinedButton(
                  key: Key('address_set_default_${address.id}'),
                  onPressed: (isMutating || actionsLocked) ? null : onSetDefault,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: AppColors.brandSecondary,
                    side: const BorderSide(color: AppColors.brandSecondary),
                  ),
                  child: const Text('Jadikan Utama'),
                ),
              OutlinedButton(
                key: Key('address_edit_${address.id}'),
                onPressed: (isMutating || actionsLocked) ? null : onEdit,
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Ubah'),
              ),
              TextButton(
                key: Key('address_delete_${address.id}'),
                onPressed: (isMutating || actionsLocked) ? null : onDelete,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: AppColors.stateDanger,
                ),
                child: isMutating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Hapus'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
