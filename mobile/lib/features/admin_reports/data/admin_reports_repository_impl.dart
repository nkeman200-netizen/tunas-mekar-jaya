import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

class AdminReportsRepositoryImpl implements AdminReportsRepository {
  const AdminReportsRepositoryImpl(this._remote);

  final AdminReportsRemoteDatasource _remote;

  @override
  Future<ApiResult<OwnerSalesReport>> getSalesReport({
    SalesReportPeriod period = SalesReportPeriod.last30Days,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return guardApiCall(
      () => _remote.getSalesReport(
        period: period,
        startDate: startDate,
        endDate: endDate,
      ),
    );
  }
}
