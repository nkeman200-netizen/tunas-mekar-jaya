import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

export 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';

class StorefrontProductCard extends StatelessWidget {
  const StorefrontProductCard({
    required this.product,
    required this.onTap,
    super.key,
  });

  final StorefrontProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Container(
                color: AppColors.surfaceBotanicalTint,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductNetworkImage(
                      imageUrl: product.primaryImageUrl,
                      iconSize: 36,
                    ),
                    if (product.isOutOfStock)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusStatus),
                            border: Border.all(color: AppColors.stateDanger),
                          ),
                          child: Text(
                            'Stok Habis',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.stateDanger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.smMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: AppTypography.cardTitle.copyWith(fontSize: 14),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(product.price),
                      style: AppTypography.price.copyWith(fontSize: 14),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.growingMedium ??
                                product.categoryName ??
                                'Tunas Mekar',
                            style: AppTypography.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (product.reviewCount > 0) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.stateWarning,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${product.ratingAvg.toStringAsFixed(1)} (${product.reviewCount})',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.inkPrimary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                        if (product.butuhKemasanProtektif) ...[
                          const SizedBox(width: 4),
                          const Tooltip(
                            message: 'Butuh Kemasan Protektif',
                            child: Icon(
                              Icons.shield_outlined,
                              size: 15,
                              color: AppColors.stateSuccess,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
