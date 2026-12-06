import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/data/admin_ops_models.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

class AdminOpsRemoteDatasource {
  const AdminOpsRemoteDatasource(this._dio);

  final Dio _dio;

  Future<AdminDashboardSummaryModel> getDashboardSummary() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/dashboard');
    return AdminDashboardSummaryModel.fromJson(_requireMapData(res.data));
  }

  Future<StoreSettingsModel> getStoreSettings() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/store-settings');
    return StoreSettingsModel.fromJson(_requireMapData(res.data));
  }

  Future<StoreSettingsModel> updateStoreSettings(
    UpdateStoreSettingsInput input,
  ) async {
    final res = await _dio.put<Map<String, dynamic>>(
      '/admin/store-settings',
      data: input.toJson(),
    );
    return StoreSettingsModel.fromJson(_requireMapData(res.data));
  }

  Future<AdminPaginatedStaff> listStaff({
    int page = 1,
    int perPage = 20,
    String status = 'all',
    String? search,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'per_page': perPage,
      'status': status,
    };
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final res = await _dio.get<Map<String, dynamic>>(
      '/admin/staff',
      queryParameters: query,
    );
    final body = res.data;
    final rawList = body?['data'];
    final rawMeta = body?['meta'];
    if (rawList is! List || rawMeta is! Map<String, dynamic>) {
      throw const ServerFailure(message: 'Format respons daftar karyawan tidak valid.');
    }

    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(AdminStaffUserModel.fromJson)
        .toList(growable: false);

    return AdminPaginatedStaff(
      items: items,
      page: (rawMeta['page'] as num?)?.toInt() ?? page,
      perPage: (rawMeta['perPage'] as num?)?.toInt() ?? perPage,
      total: (rawMeta['total'] as num?)?.toInt() ?? items.length,
      totalPages: (rawMeta['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  Future<AdminStaffUserModel> createStaff({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/staff',
      data: {
        'name': name.trim(),
        'email': email.trim(),
        'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
        'password': password,
      },
    );
    return AdminStaffUserModel.fromJson(_requireMapData(res.data));
  }

  Future<AdminStaffUserModel> updateStaff(
    int id, {
    required String name,
    String? phone,
    required bool isActive,
    String? password,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
      'is_active': isActive,
    };
    if (password != null && password.isNotEmpty) {
      payload['password'] = password;
    }

    final res = await _dio.put<Map<String, dynamic>>(
      '/admin/staff/$id',
      data: payload,
    );
    return AdminStaffUserModel.fromJson(_requireMapData(res.data));
  }

  Future<AdminStaffUserModel> updateStaffStatus(
    int id, {
    required bool isActive,
  }) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/admin/staff/$id/status',
      data: {'is_active': isActive},
    );
    return AdminStaffUserModel.fromJson(_requireMapData(res.data));
  }

  Map<String, dynamic> _requireMapData(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerFailure(message: 'Format respons server tidak valid.');
    }
    return data;
  }
}
