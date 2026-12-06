import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';

class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._dio);

  final Dio _dio;

  Future<AuthUserModel> fetchProfile() async {
    final response = await _dio.get<Map<String, dynamic>>('/profile');
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons /profile tidak memiliki objek data.');
    }
    return AuthUserModel.fromJson(data);
  }

  Future<AuthUserModel> updateProfile({
    required String name,
    required String? phone,
  }) async {
    final trimmedPhone = phone?.trim();
    final response = await _dio.put<Map<String, dynamic>>(
      '/profile',
      data: {
        'name': name.trim(),
        // Wajib kirim key 'phone' eksplisit (termasuk null) agar server menghapus nomor lama
        'phone': (trimmedPhone == null || trimmedPhone.isEmpty) ? null : trimmedPhone,
      },
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons PUT /profile tidak memiliki objek data.');
    }
    return AuthUserModel.fromJson(data);
  }
}
