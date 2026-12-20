import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';

class AdminProductCard extends StatelessWidget {
  const AdminProductCard({
    required this.product,
    required this.isMutating,
    required this.actionsLocked,
    required this.onAdjustStock,
    required this.onEdit,
    required this.onArchive,
    required this.onRestore,
    super.key,
  });

  final AdminProduct product;
  final bool isMutating;
  final bool actionsLocked;
  final VoidCallback onAdjustStock;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final VoidCallback onRestore;

  String _formatRupiah(int amount) {
    final raw = amount.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final revIdx = raw.length - i;
      buffer.write(raw[i]);
      if (revIdx > 1 && revIdx % 3 == 1) {
        buffer.write('.');
      }
    }
    return 'Rp $buffer';
  }

  @override
  Widget build(BuildContext context) {
    final disabled = isMutating || actionsLocked;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: product.isArchived ? AppColors.surfaceWarmPaper : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: product.isLowStock ? AppColors.stateWarning : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: ClipRRect(
                  borderRadius:
                      BorderRadius.circular(AppSpacing.radiusButton - 1),
                  child: ProductNetworkImage(
                    imageUrl: product.primaryImageUrl,
                    fallbackIcon: product.isArchived
                        ? Icons.archive_outlined
                        : Icons.eco_outlined,
                    iconColor: product.isArchived
                        ? AppColors.inkSecondary
                        : AppColors.stateSuccess,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.smMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: AppTypography.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      product.categoryName ?? 'Tanpa Kategori',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text(
                          _formatRupiah(product.price),
                          style: AppTypography.price,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(
                          'Stok: ${product.stock}',
                          style: AppTypography.tabularMeta.copyWith(
                            color: product.isLowStock
                                ? AppColors.stateWarning
                                : AppColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (product.isArchived)
                _StatusChip(label: 'Diarsipkan', color: AppColors.inkSecondary)
              else if (!product.isActive)
                _StatusChip(label: 'Nonaktif', color: AppColors.inkSecondary),
              if (product.isLowStock)
                _StatusChip(label: 'Stok Menipis', color: AppColors.stateWarning),
              if (product.butuhKemasanProtektif)
                _StatusChip(label: 'Kemasan Protektif', color: AppColors.stateSuccess),
            ],
          ),
          const SizedBox(height: AppSpacing.smMd),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (!product.isArchived) ...[
                OutlinedButton(
                  key: Key('admin_product_stock_${product.id}'),
                  onPressed: disabled ? null : onAdjustStock,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: const Text('Stok'),
                ),
                OutlinedButton(
                  key: Key('admin_product_edit_${product.id}'),
                  onPressed: disabled ? null : onEdit,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: const Text('Ubah'),
                ),
                TextButton(
                  key: Key('admin_product_archive_${product.id}'),
                  onPressed: disabled ? null : onArchive,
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
                      : const Text('Arsipkan'),
                ),
              ] else
                OutlinedButton(
                  key: Key('admin_product_restore_${product.id}'),
                  onPressed: disabled ? null : onRestore,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: AppColors.stateSuccess,
                    side: const BorderSide(color: AppColors.stateSuccess),
                  ),
                  child: isMutating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Pulihkan'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceBotanicalTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
