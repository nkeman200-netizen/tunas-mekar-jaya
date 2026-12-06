import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

class StorefrontProductDetailContent extends StatelessWidget {
  const StorefrontProductDetailContent({
    required this.detail,
    required this.onOpenProduct,
    super.key,
  });

  final StorefrontProductDetail detail;
  final ValueChanged<StorefrontProduct> onOpenProduct;

  @override
  Widget build(BuildContext context) {
    final p = detail.product;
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
              child: const Center(
                child: Icon(Icons.eco_outlined, size: 56, color: AppColors.stateSuccess),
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
