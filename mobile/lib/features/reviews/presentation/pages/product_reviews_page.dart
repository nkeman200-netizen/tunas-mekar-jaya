import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/product_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/widgets/review_shared_widgets.dart';

class ProductReviewsPage extends StatelessWidget {
  const ProductReviewsPage({
    this.productTitle,
    this.onBack,
    super.key,
  });

  final String? productTitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: 'Kembali',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
              ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ulasan Produk'),
            if (productTitle != null && productTitle!.trim().isNotEmpty)
              Text(
                productTitle!,
                style: AppTypography.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<ProductReviewsCubit, ProductReviewsState>(
        listener: (context, state) {
          if (state.loadFailure != null && state.items.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.loadFailure!.message)),
            );
            context.read<ProductReviewsCubit>().clearLoadFailure();
          }
        },
        builder: (context, state) {
          final cubit = context.read<ProductReviewsCubit>();
          return Column(
            children: [
              _FilterStrip(state: state, cubit: cubit),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildContent(context, state, cubit)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ProductReviewsState state,
    ProductReviewsCubit cubit,
  ) {
    if (state.status == ProductReviewsStatus.initial ||
        (state.status == ProductReviewsStatus.loading && state.items.isEmpty)) {
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (_, _) => Container(
          height: 112,
          decoration: BoxDecoration(
            color: AppColors.surfaceWarmPaper,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
        ),
      );
    }

    if (state.status == ProductReviewsStatus.error && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure?.message ?? 'Gagal memuat daftar ulasan.',
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () => cubit.loadReviews(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      final hasFilter = state.ratingFilter != null || state.withPhotosOnly;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.rate_review_outlined,
                size: 48,
                color: AppColors.inkSecondary,
              ),
              const SizedBox(height: AppSpacing.smMd),
              Text(
                hasFilter
                    ? 'Tidak ada ulasan yang cocok dengan filter.'
                    : 'Belum ada ulasan pembeli untuk produk ini.',
                style: AppTypography.body.copyWith(
                  color: AppColors.inkSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (hasFilter) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: () => cubit.resetFilters(),
                  child: const Text('Reset Filter'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => cubit.loadReviews(showLoading: false),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          if (index < state.items.length) {
            return PublicReviewCard(review: state.items[index]);
          }
          if (state.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Column(
            children: [
              if (state.loadMoreFailure != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    state.loadMoreFailure!.message,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.stateDanger,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 48),
                  ),
                  onPressed: () => cubit.loadMore(),
                  child: const Text('Muat Lebih Banyak'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterStrip extends StatelessWidget {
  const _FilterStrip({required this.state, required this.cubit});

  final ProductReviewsState state;
  final ProductReviewsCubit cubit;

  @override
  Widget build(BuildContext context) {
    final allSelected = state.ratingFilter == null && !state.withPhotosOnly;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: allSelected,
            onSelected: (_) => cubit.resetFilters(),
          ),
          const SizedBox(width: AppSpacing.sm),
          FilterChip(
            label: const Text('Dengan Foto'),
            selected: state.withPhotosOnly,
            onSelected: (val) => cubit.setWithPhotosOnly(val),
          ),
          for (var star = 5; star >= 1; star--) ...[
            const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: state.ratingFilter == star
                        ? AppColors.canvasBg
                        : AppColors.stateWarning,
                  ),
                  const SizedBox(width: 4),
                  Text('$star'),
                ],
              ),
              selected: state.ratingFilter == star,
              onSelected: (selected) =>
                  cubit.setRatingFilter(selected ? star : null),
            ),
          ],
        ],
      ),
    );
  }
}
