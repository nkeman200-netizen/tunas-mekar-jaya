import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_models.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/cubit/owner_sales_report_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/pages/admin_owner_reports_page.dart';

import '../fixtures/admin_reports_fixtures.dart';

class _MockAdminReportsRepository extends Mock
    implements AdminReportsRepository {}

void main() {
  late OwnerSalesReport sampleReport;
  late OwnerSalesReport emptyReport;

  setUpAll(() {
    registerFallbackValue(SalesReportPeriod.last30Days);
  });

  setUp(() {
    sampleReport = OwnerSalesReportModel.fromJson(
      AdminReportsFixtures.salesReportLoadedEnvelope['data'] as Map<String, dynamic>,
    );
    emptyReport = OwnerSalesReportModel.fromJson(
      AdminReportsFixtures.salesReportEmptyData,
    );
  });

  group('AdminOwnerReportsPage', () {
    testWidgets('menampilkan KPI omzet, pembatalan/refund, top produk, tren harian & mendukung ganti filter ke Empty state', (tester) async {
      final repo = _MockAdminReportsRepository();
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last30Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(sampleReport));
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.today,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(emptyReport));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<OwnerSalesReportCubit>(
            create: (_) => OwnerSalesReportCubit(repository: repo)..loadReport(),
            child: AdminOwnerReportsPage(onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Laporan Penjualan'), findsOneWidget);
      expect(find.text('Rp1.050.000'), findsOneWidget);

      final listScrollable = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('-Rp20.000'),
        250,
        scrollable: listScrollable,
      );
      expect(find.text('-Rp20.000'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Monstera Deliciosa Variegata'),
        250,
        scrollable: listScrollable,
      );
      expect(find.text('Monstera Deliciosa Variegata'), findsOneWidget);

      await tester.tap(find.byKey(const Key('reports_period_today')));
      await tester.pumpAndSettle();

      expect(
        find.text('Belum ada transaksi terbayar pada periode ini.'),
        findsOneWidget,
      );
    });

    testWidgets('ganti periode gagal menampilkan Error State penuh tanpa angka periode lama & mendukung Coba Lagi', (tester) async {
      final repo = _MockAdminReportsRepository();
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last30Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(sampleReport));
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last7Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer(
        (_) async => const ApiError(ServerFailure(message: 'Server sedang sibuk.')),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<OwnerSalesReportCubit>(
            create: (_) => OwnerSalesReportCubit(repository: repo)..loadReport(),
            child: AdminOwnerReportsPage(onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('reports_period_7d')));
      await tester.pumpAndSettle();

      expect(find.text('Server sedang sibuk.'), findsOneWidget);
      expect(find.text('Rp1.050.000'), findsNothing);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Klik Coba Lagi -> berhasil memuat data 7d, lalu Refresh gagal -> SnackBar tanpa menghapus data
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last7Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(sampleReport));

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Rp1.050.000'), findsOneWidget);

      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last7Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer(
        (_) async => const ApiError(NetworkFailure(message: 'Gagal menyegarkan laporan.')),
      );

      await tester.tap(find.byKey(const Key('reports_refresh_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Gagal menyegarkan laporan.'), findsOneWidget);
      expect(find.text('Rp1.050.000'), findsOneWidget);
    });
  });
}
