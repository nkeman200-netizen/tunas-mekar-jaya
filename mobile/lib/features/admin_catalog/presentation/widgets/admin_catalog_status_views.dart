import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

class AdminCatalogErrorView extends StatelessWidget {
  const AdminCatalogErrorView({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: AppTypography.body.copyWith(color: AppColors.stateDanger),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminCatalogEmptyView extends StatelessWidget {
  const AdminCatalogEmptyView({
    required this.isFiltered,
    required this.onResetFilters,
    required this.onAddProduct,
    super.key,
  });

  final bool isFiltered;
  final VoidCallback onResetFilters;
  final VoidCallback onAddProduct;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.eco_outlined, size: 40, color: AppColors.stateSuccess),
            const SizedBox(height: AppSpacing.md),
            Text(
              isFiltered
                  ? 'Tidak Ada Produk yang Cocok'
                  : 'Belum Ada Produk di Katalog',
              style: AppTypography.sectionHeader,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              isFiltered
                  ? 'Coba ubah kata kunci atau reset filter status dan stok.'
                  : 'Tambahkan tanaman hias, media tanam, atau perlengkapan berkebun untuk mulai berjualan.',
              style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (isFiltered)
              OutlinedButton(
                key: const Key('admin_catalog_reset_filter_btn'),
                onPressed: onResetFilters,
                child: const Text('Reset Filter'),
              )
            else
              ElevatedButton(
                key: const Key('admin_catalog_empty_add_btn'),
                onPressed: onAddProduct,
                child: const Text('Tambah Produk Pertama'),
              ),
          ],
        ),
      ),
    );
  }
}
