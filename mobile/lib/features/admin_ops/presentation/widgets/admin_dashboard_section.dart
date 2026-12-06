import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_state.dart';

class AdminDashboardSection extends StatelessWidget {
  const AdminDashboardSection({
    required this.onOpenCatalog,
    super.key,
  });

  final VoidCallback onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
      builder: (context, state) {
        return switch (state) {
          AdminDashboardInitial() || AdminDashboardLoading() => Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Center(child: CircularProgressIndicator()),
            ),
          AdminDashboardFailure(:final failure) => Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarmPaper,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(color: AppColors.stateDanger),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      failure.message,
                      style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        context.read<AdminDashboardCubit>().loadSummary(),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          AdminDashboardLoaded(:final summary) => _DashboardLoadedContent(
              summary: summary,
              onRefresh: () => context.read<AdminDashboardCubit>().loadSummary(),
              onOpenCatalog: onOpenCatalog,
            ),
        };
      },
    );
  }
}

class _DashboardLoadedContent extends StatelessWidget {
  const _DashboardLoadedContent({
    required this.summary,
    required this.onRefresh,
    required this.onOpenCatalog,
  });

  final AdminDashboardSummary summary;
  final VoidCallback onRefresh;
  final VoidCallback onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Ringkasan Hari Ini', style: AppTypography.cardTitle),
            ),
            IconButton(
              tooltip: 'Muat ulang ringkasan',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Pesanan Hari Ini',
                value: '${summary.todayOrdersCount}',
                accentColor: AppColors.brandPrimary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                label: 'Perlu Diproses',
                value: '${summary.pendingProcessOrdersCount}',
                accentColor: AppColors.stateWarning,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Produk Aktif',
                value: '${summary.activeProductsCount}',
                accentColor: AppColors.stateSuccess,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                label: 'Stok Menipis',
                value: '${summary.lowStockProductsCount}',
                accentColor: summary.lowStockProductsCount > 0
                    ? AppColors.stateDanger
                    : AppColors.inkSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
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
                  const Expanded(
                    child: Text('Perhatian Stok Menipis', style: AppTypography.cardTitle),
                  ),
                  TextButton(
                    onPressed: onOpenCatalog,
                    child: const Text('Kelola'),
                  ),
                ],
              ),
              if (summary.lowStockProducts.isEmpty)
                Text(
                  'Seluruh stok produk aktif dalam kondisi aman (> 5).',
                  style: AppTypography.caption.copyWith(color: AppColors.inkSecondary),
                )
              else
                for (var i = 0; i < summary.lowStockProducts.length; i++) ...[
                  if (i > 0)
                    const Divider(height: AppSpacing.md, color: AppColors.borderSubtle),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              summary.lowStockProducts[i].name,
                              style: AppTypography.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (summary.lowStockProducts[i].categoryName != null)
                              Text(
                                summary.lowStockProducts[i].categoryName!,
                                style: AppTypography.caption,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Sisa ${summary.lowStockProducts[i].stock}',
                        style: AppTypography.tabularMeta.copyWith(
                          color: AppColors.stateDanger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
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
          Text(label, style: AppTypography.caption),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: AppTypography.sectionHeader.copyWith(
              color: accentColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
