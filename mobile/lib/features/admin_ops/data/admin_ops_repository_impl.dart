import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/data/admin_ops_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

class AdminOpsRepositoryImpl implements AdminOpsRepository {
  const AdminOpsRepositoryImpl(this._datasource);

  final AdminOpsRemoteDatasource _datasource;

  @override
  Future<ApiResult<AdminDashboardSummary>> getDashboardSummary() {
    return guardApiCall(_datasource.getDashboardSummary);
  }

  @override
  Future<ApiResult<StoreSettings>> getStoreSettings() {
    return guardApiCall(_datasource.getStoreSettings);
  }

  @override
  Future<ApiResult<StoreSettings>> updateStoreSettings(
    UpdateStoreSettingsInput input,
  ) {
    return guardApiCall(() => _datasource.updateStoreSettings(input));
  }

  @override
  Future<ApiResult<AdminPaginatedStaff>> listStaff({
    int page = 1,
    int perPage = 20,
    String status = 'all',
    String? search,
  }) {
    return guardApiCall(
      () => _datasource.listStaff(
        page: page,
        perPage: perPage,
        status: status,
        search: search,
      ),
    );
  }

  @override
  Future<ApiResult<AdminStaffUser>> createStaff({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) {
    return guardApiCall(
      () => _datasource.createStaff(
        name: name,
        email: email,
        phone: phone,
        password: password,
      ),
    );
  }

  @override
  Future<ApiResult<AdminStaffUser>> updateStaff(
    int id, {
    required String name,
    String? phone,
    required bool isActive,
    String? password,
  }) {
    return guardApiCall(
      () => _datasource.updateStaff(
        id,
        name: name,
        phone: phone,
        isActive: isActive,
        password: password,
      ),
    );
  }

  @override
  Future<ApiResult<AdminStaffUser>> updateStaffStatus(
    int id, {
    required bool isActive,
  }) {
    return guardApiCall(
      () => _datasource.updateStaffStatus(id, isActive: isActive),
    );
  }
}
