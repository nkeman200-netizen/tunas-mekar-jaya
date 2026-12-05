import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';

/// Factory Dio HTTP client terpusat untuk seluruh DataSource/Repository.
class DioClient {
  DioClient({
    String? baseUrl,
    List<Interceptor> interceptors = const [],
  })  : _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        dio = _createDio(baseUrl ?? AppConfig.apiBaseUrl) {
    if (interceptors.isNotEmpty) {
      dio.interceptors.addAll(interceptors);
    }
  }

  final String _baseUrl;
  final Dio dio;

  /// Membuat instance Dio khusus refresh token tanpa AuthInterceptor (anti deadlock).
  Dio createRefreshDio() => _createDio(_baseUrl);

  static Dio _createDio(String baseUrl) {
    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        sendTimeout: kIsWeb ? null : const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
  }
}
