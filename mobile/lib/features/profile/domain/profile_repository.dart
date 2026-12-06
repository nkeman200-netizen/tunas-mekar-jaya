import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

abstract interface class ProfileRepository {
  Future<ApiResult<AuthUser>> fetchProfile();

  Future<ApiResult<AuthUser>> updateProfile({
    required String name,
    required String? phone,
  });
}
