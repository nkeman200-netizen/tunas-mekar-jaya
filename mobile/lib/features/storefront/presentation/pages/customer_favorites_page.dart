import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/customer_favorites_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

class CustomerFavoritesPage extends StatelessWidget {
  const CustomerFavoritesPage({
    required this.onOpenProduct,
    required this.onExplore,
    super.key,
  });

  final ValueChanged<StorefrontProduct> onOpenProduct;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CustomerFavoritesCubit, CustomerFavoritesState>(
      listenWhen: (prev, curr) =>
          (curr.notice != null && prev.notice != curr.notice) ||
          (curr.actionFailure != null && prev.actionFailure != curr.actionFailure),
      listener: (context, state) {
        final msg = state.actionFailure?.message ?? state.notice;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          context.read<CustomerFavoritesCubit>().clearFeedback();
        }
      },
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.loadFailure != null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.loadFailure!.message,
                    style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: () =>
                        context.read<CustomerFavoritesCubit>().loadFavorites(),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }
        if (state.items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.favorite_border, size: 40, color: AppColors.inkSecondary),
                  const SizedBox(height: AppSpacing.md),
                  const Text('Belum Ada Tanaman Favorit', style: AppTypography.sectionHeader),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Simpan tanaman pilihanmu agar mudah ditemukan kembali.',
                    style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    onPressed: onExplore,
                    child: const Text('Jelajahi Katalog'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () =>
              context.read<CustomerFavoritesCubit>().loadFavorites(),
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            itemCount: state.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final product = state.items[index];
              final isRemoving = state.removingProductId == product.id;
              return Material(
                color: AppColors.surfaceCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  side: const BorderSide(color: AppColors.borderSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onOpenProduct(product),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceBotanicalTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ProductNetworkImage(
                            imageUrl: product.primaryImageUrl,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.smMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                style: AppTypography.cardTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatRupiah(product.price),
                                style: AppTypography.price.copyWith(fontSize: 14),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                product.isOutOfStock
                                    ? 'Stok Habis'
                                    : 'Stok ${product.stock}',
                                style: AppTypography.caption.copyWith(
                                  color: product.isOutOfStock
                                      ? AppColors.stateDanger
                                      : AppColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus dari Favorit',
                          onPressed: isRemoving
                              ? null
                              : () => context
                                  .read<CustomerFavoritesCubit>()
                                  .removeFavorite(product.id),
                          icon: isRemoving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(
                                  Icons.favorite,
                                  color: AppColors.stateDanger,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
