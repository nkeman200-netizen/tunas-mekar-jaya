import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';

/// Factory Dio HTTP client terpusat untuk seluruh DataSource/Repository.
class DioClient {
  DioClient({String? baseUrl})
      : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

  final Dio dio;
}
