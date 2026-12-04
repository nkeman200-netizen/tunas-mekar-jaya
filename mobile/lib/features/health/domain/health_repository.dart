import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';

abstract interface class HealthRepository {
  Future<ApiResult<HealthStatus>> getHealth();
}
