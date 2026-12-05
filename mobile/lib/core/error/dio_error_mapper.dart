import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';

/// Memetakan DioException & ErrorResponse CI4 menjadi AppFailure yang aman.
class DioErrorMapper {
  const DioErrorMapper._();

  static AppFailure map(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const NetworkFailure(
          message: 'Koneksi ke server melebihi batas waktu. Periksa jaringan Anda.',
        );
      case DioExceptionType.connectionError:
        return const NetworkFailure(
          message: 'Tidak dapat terhubung ke server. Pastikan koneksi internet aktif.',
        );
      case DioExceptionType.cancel:
        return const NetworkFailure(
          message: 'Permintaan dibatalkan.',
        );
      case DioExceptionType.badCertificate:
        return const NetworkFailure(
          message: 'Sertifikat keamanan server tidak valid.',
        );
      case DioExceptionType.badResponse:
        return _mapBadResponse(error.response);
      case DioExceptionType.unknown:
        return const NetworkFailure(
          message: 'Terjadi gangguan jaringan. Silakan coba lagi.',
        );
    }
  }

  static AppFailure _mapBadResponse(Response<dynamic>? response) {
    final statusCode = response?.statusCode;
    final data = response?.data;

    String? code;
    String? message;
    final Map<String, String> fieldErrors = {};

    if (data is Map<String, dynamic>) {
      if (data['code'] is String && (data['code'] as String).trim().isNotEmpty) {
        code = (data['code'] as String).trim();
      }
      if (data['message'] is String && (data['message'] as String).trim().isNotEmpty) {
        message = (data['message'] as String).trim();
      }
      final rawErrors = data['errors'];
      if (rawErrors is Map) {
        for (final entry in rawErrors.entries) {
          fieldErrors[entry.key.toString()] = entry.value.toString();
        }
      }
    }

    if (statusCode == 401) {
      return AuthFailure(
        message: message ?? 'Sesi Anda telah berakhir. Silakan masuk kembali.',
        code: code ?? 'UNAUTHORIZED',
        statusCode: 401,
      );
    }

    if (statusCode == 403) {
      return ForbiddenFailure(
        message: message ?? 'Anda tidak memiliki hak akses untuk fitur ini.',
        code: code ?? 'FORBIDDEN',
        statusCode: 403,
      );
    }

    if (statusCode == 422) {
      return ValidationFailure(
        message: message ?? 'Permintaan tidak valid. Periksa kembali input Anda.',
        code: code ?? 'VALIDATION_ERROR',
        statusCode: 422,
        fieldErrors: fieldErrors,
      );
    }

    if (statusCode == 429) {
      return RateLimitFailure(
        message: message ?? 'Terlalu banyak permintaan. Silakan coba beberapa saat lagi.',
        code: code ?? 'RATE_LIMIT_EXCEEDED',
        statusCode: 429,
      );
    }

    return ServerFailure(
      message: message ?? 'Server sedang mengalami gangguan. Silakan coba lagi.',
      code: code ?? 'SERVER_ERROR',
      statusCode: statusCode,
    );
  }
}
