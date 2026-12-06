import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_catalog_filter_bar.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_catalog_status_views.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_card.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_stock_dialog.dart';

class AdminCatalogPage extends StatefulWidget {
  const AdminCatalogPage({
    required this.onOpenCategories,
    required this.onAddProduct,
    required this.onEditProduct,
    this.onBack,
    super.key,
  });

  final VoidCallback onOpenCategories;
  final VoidCallback onAddProduct;
  final ValueChanged<AdminProduct> onEditProduct;
  final VoidCallback? onBack;

  @override
  State<AdminCatalogPage> createState() => _AdminCatalogPageState();
}

class _AdminCatalogPageState extends State<AdminCatalogPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAdjustStock(BuildContext context, AdminProduct product) async {
    final newStock = await showAdminStockDialog(
      context,
      productName: product.name,
      currentStock: product.stock,
    );
    if (newStock != null && context.mounted) {
      await context.read<AdminCatalogListCubit>().updateStock(product.id, newStock);
    }
  }

  Future<void> _confirmArchive(BuildContext context, AdminProduct product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arsipkan Produk'),
        content: Text(
          'Produk "${product.name}" akan disembunyikan dari etalase tanpa menghapus riwayat pesanan (Soft Delete).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.stateDanger),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AdminCatalogListCubit>().archiveProduct(product.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminCatalogListCubit, AdminCatalogListState>(
      listenWhen: (prev, curr) =>
          (curr.mutationFailure != null && prev.mutationFailure != curr.mutationFailure) ||
          (curr.mutationNotice != null && prev.mutationNotice != curr.mutationNotice),
      listener: (context, state) {
        final msg = state.mutationFailure?.message ?? state.mutationNotice;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          context.read<AdminCatalogListCubit>().clearMutationFeedback();
        }
      },
      builder: (context, state) {
        final isFiltered =
            state.search.trim().isNotEmpty || state.status != 'all' || state.lowStockOnly;
        final hideBottomCta = state.products.isEmpty && !state.isLoading && !isFiltered;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Katalog & Stok'),
            actions: [
              TextButton.icon(
                key: const Key('admin_catalog_categories_btn'),
                onPressed: widget.onOpenCategories,
                icon: const Icon(Icons.category_outlined, size: 18),
                label: const Text('Kategori'),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: Column(
            children: [
              AdminCatalogFilterBar(
                searchController: _searchCtrl,
                selectedStatus: state.status,
                lowStockOnly: state.lowStockOnly,
                onSearchSubmitted: (v) =>
                    context.read<AdminCatalogListCubit>().setSearch(v),
                onClearSearch: () {
                  _searchCtrl.clear();
                  context.read<AdminCatalogListCubit>().setSearch('');
                },
                onStatusChanged: (code) =>
                    context.read<AdminCatalogListCubit>().setStatusFilter(code),
                onToggleLowStock: () =>
                    context.read<AdminCatalogListCubit>().toggleLowStock(),
              ),
              Expanded(child: _buildListBody(context, state, isFiltered: isFiltered)),
            ],
          ),
          bottomNavigationBar: hideBottomCta
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    decoration: const BoxDecoration(
                      color: AppColors.canvasBg,
                      border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        key: const Key('admin_catalog_add_btn'),
                        onPressed: widget.onAddProduct,
                        child: const Text('+ Tambah Produk Baru'),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildListBody(
    BuildContext context,
    AdminCatalogListState state, {
    required bool isFiltered,
  }) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.loadFailure != null) {
      return AdminCatalogErrorView(
        message: state.loadFailure!.message,
        onRetry: () => context.read<AdminCatalogListCubit>().loadProducts(),
      );
    }
    if (state.products.isEmpty) {
      return AdminCatalogEmptyView(
        isFiltered: isFiltered,
        onResetFilters: () {
          _searchCtrl.clear();
          context.read<AdminCatalogListCubit>().resetFilters();
        },
        onAddProduct: widget.onAddProduct,
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<AdminCatalogListCubit>().loadProducts(),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.products.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          if (index >= state.products.length) {
            return Center(
              child: OutlinedButton(
                onPressed: state.isLoadingMore
                    ? null
                    : () => context.read<AdminCatalogListCubit>().loadMore(),
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Muat Lebih Banyak'),
              ),
            );
          }

          final product = state.products[index];
          return AdminProductCard(
            product: product,
            isMutating: state.mutatingProductId == product.id,
            actionsLocked: state.mutatingProductId != null,
            onAdjustStock: () => _handleAdjustStock(context, product),
            onEdit: () => widget.onEditProduct(product),
            onArchive: () => _confirmArchive(context, product),
            onRestore: () =>
                context.read<AdminCatalogListCubit>().restoreProduct(product.id),
          );
        },
      ),
    );
  }
}
