import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_models.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

class AdminReportsRemoteDatasource {
  const AdminReportsRemoteDatasource(this._dio);

  final Dio _dio;

  Future<OwnerSalesReport> getSalesReport({
    SalesReportPeriod period = SalesReportPeriod.last30Days,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final query = <String, dynamic>{
      'period': period.apiValue,
      if (period == SalesReportPeriod.custom && startDate != null)
        'start_date': _formatYmd(startDate),
      if (period == SalesReportPeriod.custom && endDate != null)
        'end_date': _formatYmd(endDate),
    };

    final res = await _dio.get<dynamic>(
      '/admin/owner/reports/sales',
      queryParameters: query,
    );

    return OwnerSalesReportModel.fromJson(_extractDataMap(res.data));
  }

  /// Memformat kalender lokal murni YYYY-MM-DD tanpa konversi `.toUtc()` yang dapat menggeser tanggal.
  String _formatYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> _extractDataMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final data = raw['data'];
      if (data is Map<String, dynamic>) {
        return data;
      }
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return raw;
    }
    if (raw is Map) {
      return _extractDataMap(Map<String, dynamic>.from(raw));
    }
    return const <String, dynamic>{};
  }
}
