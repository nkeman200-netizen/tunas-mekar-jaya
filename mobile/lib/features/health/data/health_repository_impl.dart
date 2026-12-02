import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/error/dio_error_mapper.dart';
import 'package:tunas_mekar_jaya/features/health/data/health_status_model.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';

class HealthRepositoryImpl implements HealthRepository {
  const HealthRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<ApiResult<HealthStatus>> getHealth() async {
    try {
      final response = await _dio.get<dynamic>('/health');
      final body = response.data;
      if (body is! Map<String, dynamic>) {
        return const ApiError<HealthStatus>(
          ServerFailure(
            message: 'Format respons server tidak dikenali.',
            code: 'INVALID_RESPONSE',
          ),
        );
      }

      return ApiSuccess<HealthStatus>(HealthStatusModel.fromJson(body));
    } on DioException catch (e) {
      return ApiError<HealthStatus>(DioErrorMapper.map(e));
    } on FormatException catch (e) {
      return ApiError<HealthStatus>(
        ServerFailure(
          message: e.message,
          code: 'INVALID_PAYLOAD',
        ),
      );
    }
  }
}
