import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_models.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/cubit/owner_sales_report_cubit.dart';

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

  group('OwnerSalesReportCubit', () {
    test('loadReport, ganti periode mengosongkan report lama (anti-mismatch), & _reqSeq menjaga race', () async {
      final repo = _MockAdminReportsRepository();
      final slow7d = Completer<ApiResult<OwnerSalesReport>>();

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
      ).thenAnswer((_) => slow7d.future);

      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.today,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(emptyReport));

      final cubit = OwnerSalesReportCubit(repository: repo);
      await cubit.loadReport();
      expect(cubit.state.report, sampleReport);
      expect(cubit.state.selectedPeriod, SalesReportPeriod.last30Days);

      // Pindah ke 7d -> report lama wajib dikosongkan segera saat loading periode baru tanpa state transien loaded+null
      final emitted = <OwnerSalesReportState>[];
      final sub = cubit.stream.listen(emitted.add);
      final f7d = cubit.selectPeriod(SalesReportPeriod.last7Days);
      expect(cubit.state.selectedPeriod, SalesReportPeriod.last7Days);
      expect(cubit.state.report, isNull);
      expect(cubit.state.status, OwnerSalesReportStatus.loading);
      expect(
        emitted.any((s) => s.status == OwnerSalesReportStatus.loaded && s.report == null),
        false,
      );
      await sub.cancel();

      // Sebelum 7d selesai, user langsung klik Hari Ini (today)
      await cubit.selectPeriod(SalesReportPeriod.today);
      expect(cubit.state.selectedPeriod, SalesReportPeriod.today);
      expect(cubit.state.report, emptyReport);

      // 7d yang terlambat datang harus diabaikan (_reqSeq guard)
      slow7d.complete(ApiSuccess(sampleReport));
      await f7d;
      expect(cubit.state.selectedPeriod, SalesReportPeriod.today);
      expect(cubit.state.report, emptyReport);
    });

    test('refresh menjaga report lama saat gagal & custom range > 90 hari (UTC DST-safe) ditolak client', () async {
      final repo = _MockAdminReportsRepository();
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last30Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer((_) async => ApiSuccess(sampleReport));

      final cubit = OwnerSalesReportCubit(repository: repo);
      await cubit.loadReport();

      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.last30Days,
          startDate: null,
          endDate: null,
        ),
      ).thenAnswer(
        (_) async => const ApiError(NetworkFailure(message: 'Koneksi terputus.')),
      );

      await cubit.refresh();
      expect(cubit.state.report, sampleReport);
      expect(cubit.state.actionFailure?.message, 'Koneksi terputus.');

      // 91 hari inklusif (2026-09-08..2026-12-07) harus ditolak tanpa menembak repository & tidak mengubah periode aktif
      final ok = await cubit.selectCustomRange(
        DateTime(2026, 9, 8),
        DateTime(2026, 12, 7),
      );
      expect(ok, false);
      expect(cubit.state.selectedPeriod, SalesReportPeriod.last30Days);
      expect(cubit.state.report, sampleReport);

      // startDate > endDate ditolak
      final reversed = await cubit.selectCustomRange(
        DateTime(2026, 12, 8),
        DateTime(2026, 12, 7),
      );
      expect(reversed, false);

      // Tepat 90 hari inklusif (2026-09-09..2026-12-07) harus diterima
      when(
        () => repo.getSalesReport(
          period: SalesReportPeriod.custom,
          startDate: DateTime(2026, 9, 9),
          endDate: DateTime(2026, 12, 7),
        ),
      ).thenAnswer((_) async => ApiSuccess(emptyReport));
      final valid90 = await cubit.selectCustomRange(
        DateTime(2026, 9, 9),
        DateTime(2026, 12, 7),
      );
      expect(valid90, true);
      expect(cubit.state.selectedPeriod, SalesReportPeriod.custom);
      expect(cubit.state.report, emptyReport);
    });
  });
}
