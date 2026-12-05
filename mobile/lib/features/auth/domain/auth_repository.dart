import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// Kontrak repository autentikasi antara Presentation (Cubits) dan Data Layer.
abstract interface class AuthRepository {
  Future<ApiResult<AuthUser>> register({
    required String name,
    required String email,
    required String password,
  });

  Future<ApiResult<AuthUser>> login({
    required String email,
    required String password,
  });

  Future<ApiResult<AuthUser>> fetchCurrentUser();

  Future<ApiResult<void>> forgotPassword({
    required String email,
  });

  Future<ApiResult<void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });

  Future<ApiResult<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> logout();
}
