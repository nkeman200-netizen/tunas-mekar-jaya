import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/error/dio_error_mapper.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// Implementasi AuthRepository lengkap dengan 4A (changePassword) & A2 (Explicit Refresh-Then-Logout).
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required this._remoteDataSource,
    required this._tokenStorage,
  });

  final AuthRemoteDataSource _remoteDataSource;
  final TokenStorage _tokenStorage;

  Future<void>? _activeLogout;

  @override
  Future<ApiResult<AuthUser>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    return _guard(() async {
      final session = await _remoteDataSource.register(
        name: name,
        email: email,
        password: password,
      );
      await _tokenStorage.saveTokens(session.tokens);
      return session.user;
    });
  }

  @override
  Future<ApiResult<AuthUser>> login({
    required String email,
    required String password,
  }) async {
    return _guard(() async {
      final session = await _remoteDataSource.login(
        email: email,
        password: password,
      );
      await _tokenStorage.saveTokens(session.tokens);
      return session.user;
    });
  }

  @override
  Future<ApiResult<AuthUser>> fetchCurrentUser() {
    return _guard(_remoteDataSource.fetchCurrentUser);
  }

  @override
  Future<ApiResult<void>> forgotPassword({required String email}) {
    return _guard(() => _remoteDataSource.forgotPassword(email: email));
  }

  @override
  Future<ApiResult<void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) {
    return _guard(
      () => _remoteDataSource.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      ),
    );
  }

  @override
  Future<ApiResult<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _guard(() async {
      final newTokens = await _remoteDataSource.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      // Keputusan 4A: timpa token lokal seketika agar sesi perangkat aktif tetap menyala.
      await _tokenStorage.saveTokens(newTokens);
    });
  }

  @override
  Future<void> logout() {
    // Re-entrancy lock mencegah 2x /auth/refresh bersamaan memicu Strict Reuse Detection (C3).
    final existing = _activeLogout;
    if (existing != null) {
      return existing;
    }

    final future = _performLogout();
    _activeLogout = future;
    return future.whenComplete(() {
      if (identical(_activeLogout, future)) {
        _activeLogout = null;
      }
    });
  }

  Future<void> _performLogout() async {
    try {
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        return;
      }

      try {
        await _remoteDataSource.logout(
          refreshToken: refreshToken,
          overrideAccessToken: null,
        );
      } on DioException catch (err) {
        // Keputusan A2 (Explicit Refresh-Then-Logout): jika JWT expired atau accessToken
        // kosong (401 UNAUTHORIZED), refresh 1x lalu cabut refresh_token BARU agar 0 token yatim.
        if (_shouldRefreshBeforeLogout(err)) {
          final refreshed = await _remoteDataSource.refreshTokens(refreshToken);
          await _remoteDataSource.logout(
            refreshToken: refreshed.tokens.refreshToken,
            overrideAccessToken: refreshed.tokens.accessToken,
          );
        }
      }
    } catch (_) {
      // Logout selalu best-effort terhadap jaringan; penyimpanan lokal wajib tetap dibersihkan.
    } finally {
      await _tokenStorage.clearTokens();
    }
  }

  bool _shouldRefreshBeforeLogout(DioException err) {
    if (err.response?.statusCode != 401) {
      return false;
    }
    final data = err.response?.data;
    if (data is! Map<String, dynamic>) {
      return false;
    }
    final code = data['code'];
    return code == 'TOKEN_EXPIRED' || code == 'UNAUTHORIZED';
  }

  Future<ApiResult<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return ApiSuccess<T>(await action());
    } on DioException catch (err) {
      return ApiError<T>(DioErrorMapper.map(err));
    } on FormatException {
      return ApiError<T>(
        const ServerFailure(
          message: 'Format data dari server tidak sesuai. Silakan coba lagi.',
          code: 'INVALID_RESPONSE',
        ),
      );
    } catch (_) {
      return ApiError<T>(
        const ServerFailure(
          message: 'Terjadi kesalahan tak terduga. Silakan coba lagi.',
          code: 'UNKNOWN_ERROR',
        ),
      );
    }
  }
}
