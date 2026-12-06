import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

abstract class AdminOpsRepository {
  Future<ApiResult<AdminDashboardSummary>> getDashboardSummary();

  Future<ApiResult<StoreSettings>> getStoreSettings();

  Future<ApiResult<StoreSettings>> updateStoreSettings(
    UpdateStoreSettingsInput input,
  );

  Future<ApiResult<AdminPaginatedStaff>> listStaff({
    int page = 1,
    int perPage = 20,
    String status = 'all',
    String? search,
  });

  Future<ApiResult<AdminStaffUser>> createStaff({
    required String name,
    required String email,
    String? phone,
    required String password,
  });

  Future<ApiResult<AdminStaffUser>> updateStaff(
    int id, {
    required String name,
    String? phone,
    required bool isActive,
    String? password,
  });

  Future<ApiResult<AdminStaffUser>> updateStaffStatus(
    int id, {
    required bool isActive,
  });
}
