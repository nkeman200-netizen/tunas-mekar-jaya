import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/health/data/health_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/health/data/health_status_model.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';

import '../fixtures/health_responses.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio mockDio;
  late HealthRepositoryImpl repository;

  setUp(() {
    mockDio = _MockDio();
    repository = HealthRepositoryImpl(mockDio);
  });

  group('HealthStatusModel.fromJson', () {
    test('parses valid OpenAPI HealthResponse fixture accurately', () {
      final model = HealthStatusModel.fromJson(HealthResponseFixtures.healthSuccessJson);

      expect(model.service, 'tunas-mekar-jaya-api');
      expect(model.version, '1.0.0');
      expect(model.timestamp, '2026-12-01T09:00:00+07:00');
    });

    test('throws FormatException when data object or required fields are missing', () {
      expect(
        () => HealthStatusModel.fromJson(const {'status': 'success'}),
        throwsFormatException,
      );
      expect(
        () => HealthStatusModel.fromJson(const {
          'data': {'service': 'tunas-mekar-jaya-api'},
        }),
        throwsFormatException,
      );
    });
  });

  group('HealthRepositoryImpl', () {
    test('returns ApiSuccess when GET /health responds 200 with valid JSON', () async {
      when(() => mockDio.get<dynamic>('/health')).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/health'),
          statusCode: 200,
          data: HealthResponseFixtures.healthSuccessJson,
        ),
      );

      final result = await repository.getHealth();

      expect(result, isA<ApiSuccess<HealthStatus>>());
      final data = (result as ApiSuccess<HealthStatus>).data;
      expect(data.service, 'tunas-mekar-jaya-api');
      expect(data.version, '1.0.0');
    });

    test('returns ApiError(ServerFailure) when response body is non-JSON', () async {
      when(() => mockDio.get<dynamic>('/health')).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/health'),
          statusCode: 200,
          data: '<html>unexpected</html>',
        ),
      );

      final result = await repository.getHealth();

      expect(result, isA<ApiError<HealthStatus>>());
      expect((result as ApiError<HealthStatus>).failure, isA<ServerFailure>());
    });

    test('maps DioException via DioErrorMapper into ApiError', () async {
      when(() => mockDio.get<dynamic>('/health')).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/health'),
          type: DioExceptionType.connectionError,
        ),
      );

      final result = await repository.getHealth();

      expect(result, isA<ApiError<HealthStatus>>());
      expect((result as ApiError<HealthStatus>).failure, isA<NetworkFailure>());
    });
  });
}
