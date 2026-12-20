import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/widgets/review_shared_widgets.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

class StorefrontProductDetailContent extends StatelessWidget {
  const StorefrontProductDetailContent({
    required this.detail,
    required this.onOpenProduct,
    this.onViewAllReviews,
    super.key,
  });

  final StorefrontProductDetail detail;
  final ValueChanged<StorefrontProduct> onOpenProduct;
  final VoidCallback? onViewAllReviews;

  @override
  Widget build(BuildContext context) {
    final p = detail.product;
    String? heroImageUrl = p.primaryImageUrl;
    if ((heroImageUrl == null || heroImageUrl.trim().isEmpty) &&
        p.images.isNotEmpty) {
      final primary = p.images.where((img) => img.isPrimary).toList();
      heroImageUrl =
          primary.isNotEmpty ? primary.first.imageUrl : p.images.first.imageUrl;
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceBotanicalTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: ClipRRect(
                borderRadius:
                    BorderRadius.circular(AppSpacing.radiusCard - 1),
                child: ProductNetworkImage(
                  imageUrl: heroImageUrl,
                  iconSize: 56,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (p.categoryName != null)
          Text(p.categoryName!, style: AppTypography.caption),
        const SizedBox(height: 4),
        Text(p.name, style: AppTypography.sectionHeader),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Text(formatRupiah(p.price), style: AppTypography.price.copyWith(fontSize: 20)),
            const Spacer(),
            Text(
              p.isOutOfStock ? 'Stok Habis' : 'Stok ${p.stock}',
              style: AppTypography.tabularMeta.copyWith(
                color: p.isOutOfStock ? AppColors.stateDanger : AppColors.stateSuccess,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (p.reviewCount > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              const Icon(
                Icons.star_rounded,
                size: 18,
                color: AppColors.stateWarning,
              ),
              const SizedBox(width: 4),
              Text(
                '${p.ratingAvg.toStringAsFixed(1)} • ${p.reviewCount} ulasan',
                style: AppTypography.tabularMeta,
              ),
            ],
          ),
        ],
        if (p.butuhKemasanProtektif) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceBotanicalTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
              border: Border.all(color: AppColors.stateSuccess),
            ),
            child: Text(
              'Tanaman Hidup — Memerlukan Kemasan Protektif Ekspedisi',
              style: AppTypography.caption.copyWith(
                color: AppColors.stateSuccess,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const Text('Spesifikasi Biologis', style: AppTypography.cardTitle),
        const SizedBox(height: AppSpacing.xs),
        _SpecRow(label: 'Berat Pengiriman', value: '${p.weightGrams} gram'),
        if (p.potSize != null) _SpecRow(label: 'Ukuran Pot', value: p.potSize!),
        if (p.leafCondition != null) _SpecRow(label: 'Kondisi Daun', value: p.leafCondition!),
        if (p.growingMedium != null) _SpecRow(label: 'Media Tanam', value: p.growingMedium!),
        const SizedBox(height: AppSpacing.md),
        const Text('Deskripsi Produk', style: AppTypography.cardTitle),
        const SizedBox(height: AppSpacing.xs),
        Text(p.description, style: AppTypography.body),
        if (p.careTips != null && p.careTips!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const Text('Panduan Perawatan Awal', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(p.careTips!, style: AppTypography.body),
        ],
        const SizedBox(height: AppSpacing.lg),
        _ProductReviewsPreviewSection(
          detail: detail,
          onViewAllReviews: onViewAllReviews,
        ),
        if (detail.relatedProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const Text('Produk Terkait & Pelengkap', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.sm),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: detail.relatedProducts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.smMd,
              mainAxisSpacing: AppSpacing.smMd,
              childAspectRatio: 0.76,
            ),
            itemBuilder: (context, index) => StorefrontProductCard(
              product: detail.relatedProducts[index],
              onTap: () => onOpenProduct(detail.relatedProducts[index]),
            ),
          ),
        ],
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.caption)),
          Expanded(
            child: Text(
              value,
              style: AppTypography.body.copyWith(fontWeight: FontWeight.w500),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductReviewsPreviewSection extends StatelessWidget {
  const _ProductReviewsPreviewSection({
    required this.detail,
    required this.onViewAllReviews,
  });

  final StorefrontProductDetail detail;
  final VoidCallback? onViewAllReviews;

  @override
  Widget build(BuildContext context) {
    final p = detail.product;
    final hasAnyReviews = p.reviewCount > 0 || detail.recentReviews.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Ulasan Pembeli', style: AppTypography.cardTitle),
            ),
            if (onViewAllReviews != null && hasAnyReviews)
              TextButton(
                onPressed: onViewAllReviews,
                child: const Text('Lihat Semua Ulasan'),
              ),
          ],
        ),
        if (!hasAnyReviews)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'Belum ada ulasan untuk produk ini.',
              style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
            ),
          )
        else ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.smMd),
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
                    const Icon(
                      Icons.star_rounded,
                      size: 20,
                      color: AppColors.stateWarning,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${p.ratingAvg.toStringAsFixed(1)} (${p.reviewCount} ulasan)',
                      style: AppTypography.tabularMeta.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.smMd,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (var star = 5; star >= 1; star--)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.stateWarning,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '$star: ${detail.ratingBreakdown[star] ?? 0}',
                            style: AppTypography.caption.copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          for (final rev in detail.recentReviews.take(3)) ...[
            const SizedBox(height: AppSpacing.sm),
            PublicReviewCard(review: rev),
          ],
        ],
      ],
    );
  }
}
