import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_state.dart';

class CartPage extends StatelessWidget {
  const CartPage({
    required this.onBack,
    required this.onExplore,
    required this.onCheckout,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onExplore;
  final ValueChanged<CheckoutArgs> onCheckout;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CartCubit, CartState>(
      listenWhen: (prev, curr) =>
          (curr.actionFailure != null && prev.actionFailure != curr.actionFailure) ||
          (curr.actionNotice != null && prev.actionNotice != curr.actionNotice) ||
          (curr.loadFailure != null &&
              prev.loadFailure != curr.loadFailure &&
              curr.cart.items.isNotEmpty),
      listener: (context, state) {
        final msg = state.actionFailure?.message ??
            state.actionNotice ??
            (state.cart.items.isNotEmpty ? state.loadFailure?.message : null);
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          context.read<CartCubit>().clearFeedback();
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Keranjang Belanja'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state),
          bottomNavigationBar: state.status == CartStatus.loaded &&
                  state.cart.items.isNotEmpty
              ? _CartBottomBar(
                  state: state,
                  onToggleAll: () => context.read<CartCubit>().toggleSelectAll(),
                  onCheckout: () {
                    final selected = state.selectedAvailableItems;
                    if (selected.isEmpty) {
                      return;
                    }
                    onCheckout(CheckoutArgs.cart(items: selected));
                  },
                )
              : null,
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, CartState state) {
    if (state.status == CartStatus.loading || state.status == CartStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.status == CartStatus.failure && state.cart.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: AppColors.stateDanger,
              ),
              const SizedBox(height: AppSpacing.smMd),
              Text(
                state.loadFailure?.message ?? 'Gagal memuat keranjang belanja.',
                style: AppTypography.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () => context.read<CartCubit>().loadCart(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.cart.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shopping_bag_outlined,
                size: 56,
                color: AppColors.inkSecondary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Keranjang Belanja Masih Kosong',
                style: AppTypography.sectionHeader,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Tambahkan tanaman hias atau perlengkapan berkebun dari katalog kami.',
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
      onRefresh: () => context.read<CartCubit>().loadCart(),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.cart.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          final item = state.cart.items[index];
          final isUpdating = state.updatingItemIds.contains(item.id);
          final isChecked =
              item.isAvailable && state.selectedIds.contains(item.id);

          return _CartItemCard(
            item: item,
            isChecked: isChecked,
            isUpdating: isUpdating,
            onToggleCheck: item.isAvailable
                ? () => context.read<CartCubit>().toggleItemSelection(item.id)
                : null,
            onDecrement: !isUpdating && item.quantity > 1
                ? () => context
                    .read<CartCubit>()
                    .updateQuantity(item.id, item.quantity - 1)
                : null,
            onIncrement: !isUpdating &&
                    item.isAvailable &&
                    item.quantity < item.stock &&
                    item.quantity < 99
                ? () => context
                    .read<CartCubit>()
                    .updateQuantity(item.id, item.quantity + 1)
                : null,
            onRemove: isUpdating
                ? null
                : () => context.read<CartCubit>().removeItem(item.id),
          );
        },
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.isChecked,
    required this.isUpdating,
    required this.onToggleCheck,
    required this.onDecrement,
    required this.onIncrement,
    required this.onRemove,
  });

  final CartItem item;
  final bool isChecked;
  final bool isUpdating;
  final VoidCallback? onToggleCheck;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Checkbox(
              key: Key('cart_item_checkbox_${item.id}'),
              value: isChecked,
              onChanged: onToggleCheck == null ? null : (_) => onToggleCheck!(),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surfaceBotanicalTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: ClipRRect(
              borderRadius:
                  BorderRadius.circular(AppSpacing.radiusButton - 1),
              child: ProductNetworkImage(
                imageUrl: item.productImageUrl,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.smMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.productName,
                        style: AppTypography.cardTitle.copyWith(fontSize: 15),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      key: Key('cart_item_delete_${item.id}'),
                      tooltip: 'Hapus item',
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      padding: EdgeInsets.zero,
                      onPressed: onRemove,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.inkSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                Text(
                  formatRupiah(item.unitPrice),
                  style: AppTypography.price.copyWith(fontSize: 14),
                ),
                if (item.butuhKemasanProtektif) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Butuh Kemasan Protektif',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.stateSuccess,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (!item.isAvailable) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.stock < item.quantity
                        ? 'Melebihi stok tersedia (${item.stock} unit). Kurangi jumlah atau hapus.'
                        : 'Produk sedang tidak tersedia.',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.stateDanger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _StepperButton(
                      key: Key('cart_item_dec_${item.id}'),
                      icon: Icons.remove,
                      tooltip: 'Kurangi jumlah',
                      onPressed: onDecrement,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.smMd,
                      ),
                      child: Text(
                        '${item.quantity}',
                        style: AppTypography.price.copyWith(fontSize: 14),
                      ),
                    ),
                    _StepperButton(
                      key: Key('cart_item_inc_${item.id}'),
                      icon: Icons.add,
                      tooltip: 'Tambah jumlah',
                      onPressed: onIncrement,
                    ),
                    const Spacer(),
                    Text(
                      formatRupiah(item.lineSubtotal),
                      style: AppTypography.price.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        onPressed: onPressed,
        child: Icon(icon, size: 18, semanticLabel: tooltip),
      ),
    );
  }
}

class _CartBottomBar extends StatelessWidget {
  const _CartBottomBar({
    required this.state,
    required this.onToggleAll,
    required this.onCheckout,
  });

  final CartState state;
  final VoidCallback onToggleAll;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final selectedCount = state.selectedAvailableItems.length;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenMargin,
          vertical: AppSpacing.smMd,
        ),
        decoration: const BoxDecoration(
          color: AppColors.canvasBg,
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: Row(
          children: [
            Checkbox(
              key: const Key('cart_select_all_checkbox'),
              value: state.isAllAvailableSelected,
              onChanged: state.cart.items.any((e) => e.isAvailable)
                  ? (_) => onToggleAll()
                  : null,
            ),
            const Text('Semua', style: AppTypography.body),
            const SizedBox(width: AppSpacing.smMd),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Total Terpilih',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  Text(
                    formatRupiah(state.selectedSubtotal),
                    style: AppTypography.price.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.smMd),
            ElevatedButton(
              key: const Key('cart_checkout_btn'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(124, 48),
              ),
              onPressed: selectedCount == 0 ? null : onCheckout,
              child: Text('Checkout ($selectedCount)'),
            ),
          ],
        ),
      ),
    );
  }
}
