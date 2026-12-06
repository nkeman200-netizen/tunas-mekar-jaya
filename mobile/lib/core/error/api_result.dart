import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/error/dio_error_mapper.dart';

/// Native Dart 3 sealed Result type (compile-time exhaustive switch, 0 code-gen).
sealed class ApiResult<T> extends Equatable {
  const ApiResult();
}

final class ApiSuccess<T> extends ApiResult<T> {
  const ApiSuccess(this.data);

  final T data;

  @override
  List<Object?> get props => [data];
}

final class ApiError<T> extends ApiResult<T> {
  const ApiError(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

/// Helper terpusat pemetaan DioException, AppFailure, FormatException, dan error tak terduga menjadi ApiResult.
Future<ApiResult<T>> guardApiCall<T>(Future<T> Function() action) async {
  try {
    return ApiSuccess<T>(await action());
  } on DioException catch (e) {
    return ApiError<T>(DioErrorMapper.map(e));
  } on AppFailure catch (e) {
    return ApiError<T>(e);
  } on FormatException catch (e) {
    return ApiError<T>(
      ServerFailure(
        message: 'Format respons server tidak valid: ${e.message}',
        code: 'INVALID_RESPONSE',
      ),
    );
  } catch (_) {
    return ApiError<T>(
      const ServerFailure(
        message: 'Terjadi kesalahan tidak terduga saat memproses permintaan.',
        code: 'UNEXPECTED_ERROR',
      ),
    );
  }
}
