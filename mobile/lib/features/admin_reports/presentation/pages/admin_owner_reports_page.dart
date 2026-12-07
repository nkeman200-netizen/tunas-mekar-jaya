import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/cubit/owner_sales_report_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/widgets/admin_owner_report_sections.dart';

class AdminOwnerReportsPage extends StatefulWidget {
  const AdminOwnerReportsPage({
    required this.onBack,
    super.key,
  });

  final VoidCallback onBack;

  @override
  State<AdminOwnerReportsPage> createState() => _AdminOwnerReportsPageState();
}

class _AdminOwnerReportsPageState extends State<AdminOwnerReportsPage> {
  DateTime _todayWibDate() {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(wib.year, wib.month, wib.day);
  }

  DateTime? _parseYmdLocal(String? raw) {
    if (raw == null) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  Future<void> _pickCustomRange(OwnerSalesReportState state) async {
    final todayWib = _todayWibDate();
    final fallbackStart = DateTime(todayWib.year, todayWib.month, todayWib.day - 6);
    var initialStart = state.customStartDate ??
        _parseYmdLocal(state.report?.startDate) ??
        fallbackStart;
    var initialEnd = state.customEndDate ??
        _parseYmdLocal(state.report?.endDate) ??
        todayWib;

    if (initialStart.isAfter(initialEnd)) {
      initialStart = initialEnd;
    }

    final baseFirst = DateTime(2024, 1, 1);
    final firstDate = initialStart.isBefore(baseFirst) ? initialStart : baseFirst;
    final lastDate = initialEnd.isAfter(todayWib) ? initialEnd : todayWib;

    if (initialStart.isBefore(firstDate)) initialStart = firstDate;
    if (initialEnd.isAfter(lastDate)) initialEnd = lastDate;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      helpText: 'Pilih Rentang Tanggal',
      cancelText: 'Batal',
      confirmText: 'Terapkan',
      saveText: 'Terapkan',
    );
    if (!mounted || picked == null) {
      return;
    }

    await context
        .read<OwnerSalesReportCubit>()
        .selectCustomRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Laporan Penjualan'),
        actions: [
          IconButton(
            key: const Key('reports_refresh_btn'),
            tooltip: 'Muat Ulang',
            onPressed: () => context.read<OwnerSalesReportCubit>().refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<OwnerSalesReportCubit, OwnerSalesReportState>(
        listener: (context, state) {
          if (state.actionFailure != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionFailure!.message)),
            );
            context.read<OwnerSalesReportCubit>().clearActionFailure();
          }
        },
        builder: (context, state) {
          final cubit = context.read<OwnerSalesReportCubit>();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    for (final p in SalesReportPeriod.values) ...[
                      ChoiceChip(
                        key: Key('reports_period_${p.apiValue}'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        label: Text(p.label),
                        selected: state.selectedPeriod == p,
                        onSelected: (_) {
                          if (p == SalesReportPeriod.custom) {
                            _pickCustomRange(state);
                          } else {
                            cubit.selectPeriod(p);
                          }
                        },
                      ),
                      if (p != SalesReportPeriod.values.last)
                        const SizedBox(width: AppSpacing.sm),
                    ],
                  ],
                ),
              ),
              if (state.isRefreshing) const LinearProgressIndicator(minHeight: 2),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state, cubit)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    OwnerSalesReportState state,
    OwnerSalesReportCubit cubit,
  ) {
    if (state.status == OwnerSalesReportStatus.initial ||
        (state.status == OwnerSalesReportStatus.loading && state.report == null)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.status == OwnerSalesReportStatus.error && state.report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure?.message ?? 'Gagal memuat laporan penjualan.',
                style: AppTypography.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: () => cubit.loadReport(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final report = state.report;
    if (report == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isEmptyPeriod = report.summary.paidOrdersCount == 0 &&
        report.summary.netOrdersCount == 0;

    return RefreshIndicator(
      onRefresh: () => cubit.refresh(),
      child: ListView(
        key: ValueKey('${report.period.apiValue}_${report.startDate}_${report.endDate}'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        children: [
          Text(
            'Periode: ${formatReportYmdToDmy(report.startDate)} - ${formatReportYmdToDmy(report.endDate)} WIB',
            style: AppTypography.tabularMeta.copyWith(
              color: AppColors.inkSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppSpacing.smMd),
          if (isEmptyPeriod) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarmPaper,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Row(
                children: [
                  Icon(Icons.bar_chart_outlined, color: AppColors.inkSecondary),
                  SizedBox(width: AppSpacing.smMd),
                  Expanded(
                    child: Text(
                      'Belum ada transaksi terbayar pada periode ini.',
                      style: AppTypography.body,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          ReportKpiGridSection(summary: report.summary),
          const SizedBox(height: AppSpacing.md),
          ReportCancellationAndBreakdownSection(summary: report.summary),
          const SizedBox(height: AppSpacing.md),
          ReportTopProductsAndTrendSection(
            topProducts: report.topProducts,
            dailyBreakdown: report.dailyBreakdown,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
