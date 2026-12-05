import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_tokens_model.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_session_result.dart';

/// Remote DataSource untuk seluruh 8 endpoint `/api/v1/auth/*`.
class AuthRemoteDataSource {
  const AuthRemoteDataSource({
    required this._dio,
    required this._refreshDio,
  });

  final Dio _dio;
  final Dio _refreshDio;

  Future<AuthSessionResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
      },
    );
    return _parseSessionResult(response.data);
  }

  Future<AuthSessionResult> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {
        'email': email,
        'password': password,
      },
    );
    return _parseSessionResult(response.data);
  }

  Future<AuthSessionResult> refreshTokens(String refreshToken) async {
    final response = await _refreshDio.post<Map<String, dynamic>>(
      '/auth/refresh',
      data: {'refresh_token': refreshToken},
    );
    return _parseSessionResult(response.data);
  }

  Future<AuthUserModel> fetchCurrentUser() async {
    final response = await _dio.get<Map<String, dynamic>>('/auth/me');
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons /auth/me tidak memiliki objek data.');
    }
    return AuthUserModel.fromJson(data);
  }

  Future<void> forgotPassword({required String email}) async {
    await _dio.post<Map<String, dynamic>>(
      '/auth/forgot-password',
      data: {'email': email},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/auth/reset-password',
      data: {
        'email': email,
        'otp': otp,
        'new_password': newPassword,
      },
    );
  }

  Future<AuthTokensModel> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/auth/password',
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons /auth/password tidak memuat pasangan token baru.');
    }
    return AuthTokensModel.fromJson(data);
  }

  Future<void> logout({
    required String refreshToken,
    String? overrideAccessToken,
  }) async {
    final hasOverride =
        overrideAccessToken != null && overrideAccessToken.isNotEmpty;

    await _dio.post<Map<String, dynamic>>(
      '/auth/logout',
      data: {'refresh_token': refreshToken},
      options: Options(
        headers: hasOverride ? {'Authorization': 'Bearer $overrideAccessToken'} : null,
        extra: {
          'skipAuthRefresh': true,
          'skipSessionExpiryNotify': true,
          if (hasOverride) 'skipAuth': true,
        },
      ),
    );
  }

  AuthSessionResult _parseSessionResult(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons auth tidak memiliki objek data.');
    }
    final userJson = data['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const FormatException('Respons auth tidak memiliki objek user.');
    }
    return AuthSessionResult(
      user: AuthUserModel.fromJson(userJson),
      tokens: AuthTokensModel.fromJson(data),
    );
  }
}
