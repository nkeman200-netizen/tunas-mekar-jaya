import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/profile/data/profile_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remoteDataSource);

  final ProfileRemoteDataSource _remoteDataSource;

  @override
  Future<ApiResult<AuthUser>> fetchProfile() {
    return guardApiCall(_remoteDataSource.fetchProfile);
  }

  @override
  Future<ApiResult<AuthUser>> updateProfile({
    required String name,
    required String? phone,
  }) {
    return guardApiCall(
      () => _remoteDataSource.updateProfile(name: name, phone: phone),
    );
  }
}
