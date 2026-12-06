import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';

class AdminProductGallerySection extends StatelessWidget {
  const AdminProductGallerySection({
    required this.isEditMode,
    required this.images,
    required this.isMutating,
    required this.isDisabled,
    required this.onPickImage,
    required this.onSetPrimary,
    required this.onDeleteImage,
    this.errorMessage,
    super.key,
  });

  final bool isEditMode;
  final List<AdminProductImage> images;
  final bool isMutating;
  final bool isDisabled;
  final ValueChanged<PickedImageOrigin> onPickImage;
  final ValueChanged<int> onSetPrimary;
  final ValueChanged<int> onDeleteImage;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final canAdd = isEditMode && !isDisabled && !isMutating && images.length < 5;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Galeri Foto Produk', style: AppTypography.cardTitle),
              ),
              Text(
                '${images.length} / 5',
                style: AppTypography.tabularMeta.copyWith(color: AppColors.inkSecondary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (!isEditMode)
            Text(
              'Simpan produk terlebih dahulu untuk mengunggah foto dari kamera atau galeri.',
              style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
            )
          else ...[
            Text(
              'Format JPG/PNG/WebP maksimal 2 MB per foto.',
              style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                errorMessage!,
                style: AppTypography.caption.copyWith(color: AppColors.stateDanger),
              ),
            ],
            const SizedBox(height: AppSpacing.smMd),
            if (images.isNotEmpty) ...[
              for (final img in images) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                    border: Border.all(
                      color: img.isPrimary ? AppColors.stateSuccess : AppColors.borderSubtle,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.photo_outlined, color: AppColors.stateSuccess),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          img.isPrimary ? 'Foto Utama (#${img.id})' : 'Foto #${img.id}',
                          style: AppTypography.body,
                        ),
                      ),
                      if (!img.isPrimary)
                        TextButton(
                          onPressed: (isDisabled || isMutating)
                              ? null
                              : () => onSetPrimary(img.id),
                          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                          child: const Text('Utama'),
                        ),
                      IconButton(
                        tooltip: 'Hapus Foto',
                        onPressed: (isDisabled || isMutating)
                            ? null
                            : () => onDeleteImage(img.id),
                        icon: const Icon(Icons.delete_outline, color: AppColors.stateDanger),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                OutlinedButton.icon(
                  key: const Key('admin_product_pick_camera_btn'),
                  onPressed: canAdd ? () => onPickImage(PickedImageOrigin.camera) : null,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Kamera'),
                ),
                OutlinedButton.icon(
                  key: const Key('admin_product_pick_gallery_btn'),
                  onPressed: canAdd ? () => onPickImage(PickedImageOrigin.gallery) : null,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
