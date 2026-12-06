import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_home_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

class StorefrontHomePage extends StatelessWidget {
  const StorefrontHomePage({
    required this.onOpenExplore,
    required this.onSelectCategory,
    required this.onOpenProduct,
    this.greetingName,
    super.key,
  });

  final VoidCallback onOpenExplore;
  final ValueChanged<int> onSelectCategory;
  final ValueChanged<StorefrontProduct> onOpenProduct;
  final String? greetingName;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StorefrontHomeCubit, StorefrontHomeState>(
      builder: (context, state) {
        return switch (state) {
          StorefrontHomeInitial() || StorefrontHomeLoading() =>
            const Center(child: CircularProgressIndicator()),
          StorefrontHomeFailure(:final failure) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screenMargin),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      failure.message,
                      style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton(
                      onPressed: () =>
                          context.read<StorefrontHomeCubit>().loadHighlights(),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          StorefrontHomeLoaded(:final highlights) => RefreshIndicator(
              onRefresh: () =>
                  context.read<StorefrontHomeCubit>().loadHighlights(),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.screenMargin),
                children: [
                  if (greetingName != null && greetingName!.trim().isNotEmpty) ...[
                    Text(
                      'Halo, ${greetingName!.trim()}',
                      style: AppTypography.sectionHeader,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Material(
                    color: AppColors.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                      side: const BorderSide(color: AppColors.borderSubtle),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('home_search_bar'),
                      onTap: onOpenExplore,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search, color: AppColors.inkSecondary),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'Cari tanaman hias, pot, atau pupuk...',
                              style: AppTypography.body
                                  .copyWith(color: AppColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (highlights.categories.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Kategori', style: AppTypography.cardTitle),
                        ),
                        TextButton(
                          onPressed: onOpenExplore,
                          child: const Text('Lihat Semua'),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: highlights.categories.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final cat = highlights.categories[index];
                          return ActionChip(
                            label: Text(cat.name),
                            onPressed: () => onSelectCategory(cat.id),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Tanaman Populer', style: AppTypography.cardTitle),
                      ),
                      TextButton(
                        onPressed: onOpenExplore,
                        child: const Text('Jelajahi'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _ProductGrid(
                    products: highlights.popularProducts,
                    onOpenProduct: onOpenProduct,
                  ),
                  if (highlights.complementaryProducts.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    const Text(
                      'Rekomendasi Produk Pelengkap',
                      style: AppTypography.cardTitle,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ProductGrid(
                      products: highlights.complementaryProducts,
                      onOpenProduct: onOpenProduct,
                    ),
                  ],
                ],
              ),
            ),
        };
      },
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.onOpenProduct,
  });

  final List<StorefrontProduct> products;
  final ValueChanged<StorefrontProduct> onOpenProduct;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'Belum ada produk tersedia saat ini.',
          style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: products.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.smMd,
        mainAxisSpacing: AppSpacing.smMd,
        childAspectRatio: 0.76,
      ),
      itemBuilder: (context, index) => StorefrontProductCard(
        product: products[index],
        onTap: () => onOpenProduct(products[index]),
      ),
    );
  }
}
