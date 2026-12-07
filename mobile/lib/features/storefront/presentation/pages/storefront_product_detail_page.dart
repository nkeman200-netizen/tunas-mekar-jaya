import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_detail_content.dart';

class StorefrontProductDetailPage extends StatefulWidget {
  const StorefrontProductDetailPage({
    required this.idOrSlug,
    required this.isAuthenticatedCustomer,
    required this.onRequireLogin,
    required this.onOpenProduct,
    this.onViewAllReviews,
    this.onAddToCart,
    this.onBuyNow,
    this.onBack,
    super.key,
  });

  final String idOrSlug;
  final bool isAuthenticatedCustomer;
  final VoidCallback onRequireLogin;
  final ValueChanged<StorefrontProduct> onOpenProduct;
  final VoidCallback? onViewAllReviews;
  final FutureOr<void> Function(StorefrontProduct)? onAddToCart;
  final ValueChanged<StorefrontProduct>? onBuyNow;
  final VoidCallback? onBack;

  @override
  State<StorefrontProductDetailPage> createState() =>
      _StorefrontProductDetailPageState();
}

class _StorefrontProductDetailPageState
    extends State<StorefrontProductDetailPage> {
  bool _isAddingToCart = false;

  Future<void> _handleAddToCart(StorefrontProduct product) async {
    if (!widget.isAuthenticatedCustomer) {
      widget.onRequireLogin();
      return;
    }
    if (_isAddingToCart || widget.onAddToCart == null) {
      return;
    }
    setState(() => _isAddingToCart = true);
    try {
      await widget.onAddToCart!(product);
    } finally {
      if (mounted) {
        setState(() => _isAddingToCart = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StorefrontDetailCubit, StorefrontDetailState>(
      listenWhen: (prev, curr) =>
          (curr.actionNotice != null && prev.actionNotice != curr.actionNotice) ||
          (curr.actionFailure != null && prev.actionFailure != curr.actionFailure),
      listener: (context, state) {
        final msg = state.actionFailure?.message ?? state.actionNotice;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          context.read<StorefrontDetailCubit>().clearActionFeedback();
        }
      },
      builder: (context, state) {
        final product = state.detail?.product;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Detail Produk'),
            actions: [
              if (product != null)
                IconButton(
                  key: const Key('product_detail_favorite_btn'),
                  tooltip: product.isFavorited ? 'Hapus Favorit' : 'Simpan Favorit',
                  onPressed: state.isTogglingFavorite
                      ? null
                      : () {
                          if (!widget.isAuthenticatedCustomer) {
                            widget.onRequireLogin();
                            return;
                          }
                          context.read<StorefrontDetailCubit>().toggleFavorite();
                        },
                  icon: Icon(
                    product.isFavorited ? Icons.favorite : Icons.favorite_border,
                    color: product.isFavorited
                        ? AppColors.stateDanger
                        : AppColors.inkPrimary,
                  ),
                ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state),
          bottomNavigationBar: product == null
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    decoration: const BoxDecoration(
                      color: AppColors.canvasBg,
                      border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('product_detail_add_cart_btn'),
                            onPressed: product.isOutOfStock || _isAddingToCart
                                ? null
                                : () => _handleAddToCart(product),
                            child: Text(_isAddingToCart ? 'Menyimpan...' : '+ Keranjang'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.smMd),
                        Expanded(
                          child: ElevatedButton(
                            key: const Key('product_detail_buy_now_btn'),
                            onPressed: product.isOutOfStock
                                ? null
                                : () {
                                    if (!widget.isAuthenticatedCustomer) {
                                      widget.onRequireLogin();
                                      return;
                                    }
                                    widget.onBuyNow?.call(product);
                                  },
                            child: const Text('Beli Sekarang'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, StorefrontDetailState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.loadFailure != null || state.detail == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure?.message ?? 'Produk tidak ditemukan.',
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () =>
                    context.read<StorefrontDetailCubit>().loadDetail(widget.idOrSlug),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return StorefrontProductDetailContent(
      detail: state.detail!,
      onOpenProduct: widget.onOpenProduct,
      onViewAllReviews: widget.onViewAllReviews,
    );
  }
}
