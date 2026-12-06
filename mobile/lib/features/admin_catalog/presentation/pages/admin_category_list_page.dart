import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_category_dialog.dart';

class AdminCategoryListPage extends StatelessWidget {
  const AdminCategoryListPage({this.onBack, super.key});

  final VoidCallback? onBack;

  Future<void> _openCreateDialog(BuildContext context) async {
    final result = await showAdminCategoryDialog(context);
    if (result != null && context.mounted) {
      await context.read<AdminCategoryCubit>().createCategory(
            name: result.name,
            description: result.description,
            isActive: result.isActive,
          );
    }
  }

  Future<void> _openEditDialog(BuildContext context, AdminCategory category) async {
    final result = await showAdminCategoryDialog(context, initial: category);
    if (result != null && context.mounted) {
      await context.read<AdminCategoryCubit>().updateCategory(
            category.id,
            name: result.name,
            description: result.description,
            isActive: result.isActive,
          );
    }
  }

  Future<void> _confirmDelete(BuildContext context, AdminCategory category) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori'),
        content: Text('Hapus kategori "${category.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.stateDanger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AdminCategoryCubit>().deleteCategory(category.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminCategoryCubit, AdminCategoryState>(
      listenWhen: (prev, curr) {
        if (curr is! AdminCategoryLoaded) {
          return false;
        }
        final prevLoaded = prev is AdminCategoryLoaded ? prev : null;
        final hasNewFailure = curr.mutationFailure != null &&
            curr.mutationFailure != prevLoaded?.mutationFailure;
        final hasNewNotice = curr.mutationNotice != null &&
            curr.mutationNotice != prevLoaded?.mutationNotice;
        return hasNewFailure || hasNewNotice;
      },
      listener: (context, state) {
        if (state is AdminCategoryLoaded) {
          final msg = state.mutationFailure?.message ?? state.mutationNotice;
          if (msg != null) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            context.read<AdminCategoryCubit>().clearMutationFeedback();
          }
        }
      },
      builder: (context, state) {
        final loaded = state is AdminCategoryLoaded ? state : null;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Kelola Kategori'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state),
          bottomNavigationBar: loaded == null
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
                        key: const Key('admin_category_add_btn'),
                        onPressed: loaded.isMutating
                            ? null
                            : () => _openCreateDialog(context),
                        child: const Text('+ Tambah Kategori Baru'),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AdminCategoryState state) {
    switch (state) {
      case AdminCategoryInitial():
      case AdminCategoryLoading():
        return const Center(child: CircularProgressIndicator());
      case AdminCategoryFailure(:final failure):
        return Center(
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
                  onPressed: () => context.read<AdminCategoryCubit>().loadCategories(),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        );
      case AdminCategoryLoaded(:final categories, :final isMutating):
        if (categories.isEmpty) {
          return const Center(
            child: Text('Belum ada kategori katalog.', style: AppTypography.body),
          );
        }
        return RefreshIndicator(
          onRefresh: () => context.read<AdminCategoryCubit>().loadCategories(),
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final cat = categories[index];
              return Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(cat.name, style: AppTypography.cardTitle),
                        ),
                        Text(
                          cat.isActive ? 'Aktif' : 'Nonaktif',
                          style: AppTypography.caption.copyWith(
                            color: cat.isActive
                                ? AppColors.stateSuccess
                                : AppColors.inkSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${cat.productCount} produk aktif · ${cat.archivedProductCount} arsip',
                      style: AppTypography.tabularMeta.copyWith(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        OutlinedButton(
                          onPressed: isMutating ? null : () => _openEditDialog(context, cat),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                          child: const Text('Ubah'),
                        ),
                        TextButton(
                          onPressed: isMutating ? null : () => _confirmDelete(context, cat),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            foregroundColor: AppColors.stateDanger,
                          ),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
    }
  }
}
