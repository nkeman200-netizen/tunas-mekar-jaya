import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_models.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

import '../fixtures/admin_reports_fixtures.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: const {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('AdminReports models & repository', () {
    test('OwnerSalesReportModel mem-parse seluruh 8 root, 19 summary, 6 top_products, & 3 daily_breakdown fields', () {
      final data =
          AdminReportsFixtures.salesReportLoadedEnvelope['data'] as Map<String, dynamic>;
      final report = OwnerSalesReportModel.fromJson(data);

      expect(report.period, SalesReportPeriod.last30Days);
      expect(report.startDate, '2026-11-08');
      expect(report.endDate, '2026-12-07');
      expect(report.timezone, 'Asia/Jakarta');
      expect(report.currency, 'IDR');

      final s = report.summary;
      expect(s.totalGrossRevenue, 1250000);
      expect(s.totalNetRevenue, 1050000);
      expect(s.refundedOrCancelledAmount, 150000);
      expect(s.pendingRefundAmount, 50000);
      expect(s.completedRefundAmount, 100000);
      expect(s.cancelRequestedAmount, 50000);
      expect(s.paidOrdersCount, 10);
      expect(s.netOrdersCount, 7);
      expect(s.completedOrdersCount, 5);
      expect(s.inProgressOrdersCount, 2);
      expect(s.cancelRequestedOrdersCount, 1);
      expect(s.cancelledOrRefundedOrdersCount, 2);
      expect(s.averageOrderValue, 150000);
      expect(s.totalProductSubtotal, 920000);
      expect(s.totalShippingCost, 110000);
      expect(s.totalProtectivePackagingFee, 40000);
      expect(s.totalVoucherDiscount, 20000);
      expect(s.expeditionOrdersCount, 5);
      expect(s.pickupOrdersCount, 2);

      expect(report.topProducts.length, 2);
      expect(report.topProducts.first.productId, 10);
      expect(report.topProducts.first.productName, 'Monstera Deliciosa Variegata');
      expect(report.topProducts.first.productSlug, 'monstera-deliciosa-variegata');
      expect(report.topProducts.first.totalQuantity, 6);
      expect(report.topProducts.first.totalRevenue, 740000);
      expect(report.topProducts.first.ordersCount, 4);

      expect(report.dailyBreakdown.length, 3);
      expect(report.dailyBreakdown[1].date, '2026-12-06');
      expect(report.dailyBreakdown[1].ordersCount, 3);
      expect(report.dailyBreakdown[1].netRevenue, 450000);
    });

    test('AdminReportsRepositoryImpl memformat YYYY-MM-DD tanpa .toUtc() shift & memetakan 403 ForbiddenFailure', () async {
      final calls = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      dio.httpClientAdapter = _MockAdapter((options) async {
        calls.add(options);
        if (options.queryParameters['period'] == 'custom') {
          return _jsonResponse(AdminReportsFixtures.salesReportLoadedEnvelope);
        }
        return _jsonResponse(
          {
            'status': 'error',
            'code': 'FORBIDDEN',
            'message': 'Hanya Owner yang diizinkan.',
          },
          statusCode: 403,
        );
      });

      final repo = AdminReportsRepositoryImpl(AdminReportsRemoteDatasource(dio));

      final customRes = await repo.getSalesReport(
        period: SalesReportPeriod.custom,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 7),
      );
      expect(customRes, isA<ApiSuccess<OwnerSalesReport>>());
      expect(calls[0].path, '/admin/owner/reports/sales');
      expect(calls[0].queryParameters, {
        'period': 'custom',
        'start_date': '2026-12-01',
        'end_date': '2026-12-07',
      });

      final errRes = await repo.getSalesReport(period: SalesReportPeriod.today);
      expect(errRes, isA<ApiError<OwnerSalesReport>>());
      expect((errRes as ApiError<OwnerSalesReport>).failure, isA<ForbiddenFailure>());
    });
  });
}
