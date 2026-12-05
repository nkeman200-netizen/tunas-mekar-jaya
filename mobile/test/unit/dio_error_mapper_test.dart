import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/error/dio_error_mapper.dart';

import '../fixtures/auth_responses.dart';
import '../fixtures/health_responses.dart';

void main() {
  final requestOptions = RequestOptions(path: '/health');

  group('DioErrorMapper', () {
    test('maps connection timeout to NetworkFailure', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionTimeout,
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<NetworkFailure>());
      expect(failure.message, isNotEmpty);
    });

    test('maps offline connectionError to NetworkFailure', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<NetworkFailure>());
    });

    test('maps 404 OpenAPI ErrorResponse to ServerFailure', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 404,
          data: HealthResponseFixtures.error404Json,
        ),
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<ServerFailure>());
      expect(failure.code, 'NOT_FOUND');
      expect(failure.statusCode, 404);
    });

    test('maps 422 OpenAPI ErrorResponse to ValidationFailure with fieldErrors', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 422,
          data: HealthResponseFixtures.error422Json,
        ),
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<ValidationFailure>());
      final validation = failure as ValidationFailure;
      expect(validation.code, 'VALIDATION_ERROR');
      expect(validation.fieldErrors['email'], 'Format email tidak valid.');
    });

    test('maps 429 RATE_LIMIT_EXCEEDED to RateLimitFailure', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 429,
          data: HealthResponseFixtures.error429Json,
        ),
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<RateLimitFailure>());
      expect(failure.code, 'RATE_LIMIT_EXCEEDED');
      expect(failure.statusCode, 429);
    });

    test('maps 500 and 503 responses to ServerFailure', () {
      for (final entry in [
        (500, HealthResponseFixtures.error500Json, 'INTERNAL_SERVER_ERROR'),
        (503, HealthResponseFixtures.error503Json, 'SERVICE_UNAVAILABLE'),
      ]) {
        final error = DioException(
          requestOptions: requestOptions,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: requestOptions,
            statusCode: entry.$1,
            data: entry.$2,
          ),
        );

        final failure = DioErrorMapper.map(error);
        expect(failure, isA<ServerFailure>());
        expect(failure.code, entry.$3);
        expect(failure.statusCode, entry.$1);
      }
    });

    test('handles non-JSON HTML error page gracefully without FormatException', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 502,
          data: '<!DOCTYPE html><html><body>502 Bad Gateway</body></html>',
        ),
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<ServerFailure>());
      expect(failure.statusCode, 502);
      expect(failure.message, isNotEmpty);
      expect(failure.message.contains('<html>'), isFalse);
    });

    test('maps 401 granular auth codes to AuthFailure', () {
      for (final entry in [
        (AuthResponseFixtures.error401TokenExpiredJson, 'TOKEN_EXPIRED'),
        (AuthResponseFixtures.error401InvalidCredentialsJson, 'INVALID_CREDENTIALS'),
        (AuthResponseFixtures.error401AccountInactiveJson, 'ACCOUNT_INACTIVE'),
        (AuthResponseFixtures.error401RefreshReusedJson, 'REFRESH_TOKEN_REUSED'),
      ]) {
        final error = DioException(
          requestOptions: requestOptions,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: requestOptions,
            statusCode: 401,
            data: entry.$1,
          ),
        );

        final failure = DioErrorMapper.map(error);

        expect(failure, isA<AuthFailure>());
        expect(failure.statusCode, 401);
        expect(failure.code, entry.$2);
      }
    });

    test('maps 403 FORBIDDEN response to ForbiddenFailure', () {
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 403,
          data: AuthResponseFixtures.error403ForbiddenJson,
        ),
      );

      final failure = DioErrorMapper.map(error);

      expect(failure, isA<ForbiddenFailure>());
      expect(failure.statusCode, 403);
      expect(failure.code, 'FORBIDDEN');
    });
  });
}
