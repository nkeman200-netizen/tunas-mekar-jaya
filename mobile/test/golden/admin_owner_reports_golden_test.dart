import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_models.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/cubit/owner_sales_report_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/pages/admin_owner_reports_page.dart';

import '../fixtures/admin_reports_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockAdminReportsRepository extends Mock
    implements AdminReportsRepository {}

void main() {
  late OwnerSalesReport sampleReport;

  setUpAll(() async {
    await loadAppFontsForGolden();
    registerFallbackValue(SalesReportPeriod.last30Days);
  });

  setUp(() {
    sampleReport = OwnerSalesReportModel.fromJson(
      AdminReportsFixtures.salesReportLoadedEnvelope['data'] as Map<String, dynamic>,
    );
  });

  testWidgets('Golden: AdminOwnerReportsPage loaded (402x874 Light Mode)',
      (tester) async {
    configureGoldenViewport(tester);
    final repo = _MockAdminReportsRepository();
    when(
      () => repo.getSalesReport(
        period: any(named: 'period'),
        startDate: any(named: 'startDate'),
        endDate: any(named: 'endDate'),
      ),
    ).thenAnswer((_) async => ApiSuccess(sampleReport));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<OwnerSalesReportCubit>(
          create: (_) => OwnerSalesReportCubit(repository: repo)..loadReport(),
          child: AdminOwnerReportsPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/admin_owner_reports_page.png'),
    );
  });
}
