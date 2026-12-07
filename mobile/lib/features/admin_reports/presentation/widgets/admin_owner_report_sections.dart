import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

String formatReportYmdToDmy(String ymd) {
  final parts = ymd.split('-');
  if (parts.length == 3) {
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
  return ymd;
}

class ReportKpiGridSection extends StatelessWidget {
  const ReportKpiGridSection({required this.summary, super.key});

  final OwnerSalesReportSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Omzet Bersih',
                value: formatRupiah(summary.totalNetRevenue),
                subtitle: '${summary.netOrdersCount} pesanan aktif',
                accentColor: AppColors.stateSuccess,
                backgroundColor: AppColors.surfaceBotanicalTint,
              ),
            ),
            const SizedBox(width: AppSpacing.smMd),
            Expanded(
              child: _KpiTile(
                label: 'Omzet Kotor',
                value: formatRupiah(summary.totalGrossRevenue),
                subtitle: '${summary.paidOrdersCount} total terbayar',
                accentColor: AppColors.inkPrimary,
                backgroundColor: AppColors.surfaceCard,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.smMd),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Pesanan Bersih',
                value: '${summary.netOrdersCount} Order',
                subtitle:
                    '${summary.completedOrdersCount} selesai • ${summary.inProgressOrdersCount} berjalan',
                accentColor: AppColors.brandSecondary,
                backgroundColor: AppColors.surfaceCard,
              ),
            ),
            const SizedBox(width: AppSpacing.smMd),
            Expanded(
              child: _KpiTile(
                label: 'Rata-rata Order',
                value: formatRupiah(summary.averageOrderValue),
                subtitle: 'Per transaksi bersih',
                accentColor: AppColors.inkPrimary,
                backgroundColor: AppColors.surfaceCard,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accentColor,
    required this.backgroundColor,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color accentColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.caption),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.price.copyWith(
                fontSize: 18,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              subtitle,
              style: AppTypography.tabularMeta.copyWith(
                fontSize: 12,
                color: AppColors.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReportCancellationAndBreakdownSection extends StatelessWidget {
  const ReportCancellationAndBreakdownSection({
    required this.summary,
    super.key,
  });

  final OwnerSalesReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final discountText = summary.totalVoucherDiscount > 0
        ? '-${formatRupiah(summary.totalVoucherDiscount)}'
        : formatRupiah(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              Text('Pembatalan & Pengembalian Dana', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.sm),
              _MetricRow(
                label: 'Ajuan Pembatalan (${summary.cancelRequestedOrdersCount} order)',
                value: formatRupiah(summary.cancelRequestedAmount),
                valueColor: summary.cancelRequestedOrdersCount > 0
                    ? AppColors.stateWarning
                    : AppColors.inkPrimary,
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Batal / Refund (${summary.cancelledOrRefundedOrdersCount} order)',
                value: formatRupiah(summary.refundedOrCancelledAmount),
                valueColor: summary.cancelledOrRefundedOrdersCount > 0
                    ? AppColors.stateDanger
                    : AppColors.inkPrimary,
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Menunggu Refund',
                value: formatRupiah(summary.pendingRefundAmount),
                valueColor: summary.pendingRefundAmount > 0
                    ? AppColors.stateWarning
                    : AppColors.inkSecondary,
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Refund Selesai',
                value: formatRupiah(summary.completedRefundAmount),
                valueColor: summary.completedRefundAmount > 0
                    ? AppColors.stateSuccess
                    : AppColors.inkSecondary,
              ),
            ],
          ),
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
              Text('Rincian Komponen & Pengiriman', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.sm),
              _MetricRow(
                label: 'Subtotal Produk',
                value: formatRupiah(summary.totalProductSubtotal),
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Ongkos Kirim',
                value: formatRupiah(summary.totalShippingCost),
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Biaya Kemasan Protektif',
                value: formatRupiah(summary.totalProtectivePackagingFee),
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Diskon Voucher',
                value: discountText,
                valueColor: summary.totalVoucherDiscount > 0
                    ? AppColors.stateSuccess
                    : AppColors.inkSecondary,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Divider(height: 1, color: AppColors.borderSubtle),
              ),
              _MetricRow(
                label: 'Metode Pengiriman Ekspedisi',
                value: '${summary.expeditionOrdersCount} order',
              ),
              const SizedBox(height: AppSpacing.xs),
              _MetricRow(
                label: 'Metode Ambil di Toko',
                value: '${summary.pickupOrdersCount} order',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReportTopProductsAndTrendSection extends StatelessWidget {
  const ReportTopProductsAndTrendSection({
    required this.topProducts,
    required this.dailyBreakdown,
    super.key,
  });

  final List<TopSellingProductItem> topProducts;
  final List<DailySalesTrendItem> dailyBreakdown;

  @override
  Widget build(BuildContext context) {
    final activeDays = dailyBreakdown
        .where((d) => d.ordersCount > 0)
        .toList(growable: false)
        .reversed
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              Text('Top 5 Produk Terlaris', style: AppTypography.cardTitle),
              const SizedBox(height: 2),
              Text(
                'Pendapatan bruto produk sebelum potongan voucher.',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.smMd),
              if (topProducts.isEmpty)
                Text(
                  'Belum ada produk terjual pada periode ini.',
                  style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                )
              else
                for (var i = 0; i < topProducts.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWarmPaper,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: AppTypography.tabularMeta.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              topProducts[i].productName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '${topProducts[i].totalQuantity} terjual • ${topProducts[i].ordersCount} transaksi',
                              style: AppTypography.tabularMeta.copyWith(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        formatRupiah(topProducts[i].totalRevenue),
                        style: AppTypography.price.copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                  if (i < topProducts.length - 1)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Divider(height: 1, color: AppColors.borderSubtle),
                    ),
                ],
            ],
          ),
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
              Text('Tren Penjualan Harian (WIB)', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.smMd),
              if (activeDays.isEmpty)
                Text(
                  'Belum ada transaksi bersih pada periode ini.',
                  style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                )
              else
                for (var i = 0; i < activeDays.length; i++) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatReportYmdToDmy(activeDays[i].date),
                              style: AppTypography.tabularMeta.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${activeDays[i].ordersCount} pesanan bersih',
                              style: AppTypography.tabularMeta.copyWith(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatRupiah(activeDays[i].netRevenue),
                        style: AppTypography.price.copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                  if (i < activeDays.length - 1)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Divider(height: 1, color: AppColors.borderSubtle),
                    ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value,
          style: AppTypography.tabularMeta.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.inkPrimary,
          ),
        ),
      ],
    );
  }
}
