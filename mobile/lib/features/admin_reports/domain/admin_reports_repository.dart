import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

abstract interface class AdminReportsRepository {
  Future<ApiResult<OwnerSalesReport>> getSalesReport({
    SalesReportPeriod period = SalesReportPeriod.last30Days,
    DateTime? startDate,
    DateTime? endDate,
  });
}
