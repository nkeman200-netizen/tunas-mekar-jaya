import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_state.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_cubit.dart';

class _MockAdminOpsRepository extends Mock implements AdminOpsRepository {}

const _sampleSummary = AdminDashboardSummary(
  todayOrdersCount: 3,
  pendingProcessOrdersCount: 1,
  pendingCancellationRequestsCount: 0,
  ordersModuleReady: false,
  activeProductsCount: 24,
  lowStockProductsCount: 2,
  archivedProductsCount: 1,
  activeStaffCount: 2,
  lowStockProducts: [
    AdminLowStockProduct(
      id: 1,
      name: 'Aglaonema Red Anjamani',
      categoryName: 'Tanaman Hias Daun',
      stock: 2,
      price: 95000,
    ),
  ],
);

const _sampleSettings = StoreSettings(
  id: 1,
  storeName: 'Tunas Mekar Jaya',
  originProvinceId: 10,
  originCityId: 105,
  originSubdistrictId: 1450,
  originLabel: 'Cilacap Tengah',
  protectivePackagingFee: 10000,
  whatsappNumber: '6281200000000',
  storeAddress: 'Jl. Gatot Subroto No. 10, Cilacap',
  updatedAt: '2026-12-06 16:00:00',
);

const _sampleStaff = AdminStaffUser(
  id: 7,
  name: 'Budi Santoso',
  email: 'budi@tunasmekarjaya.id',
  phone: '081299998888',
  role: 'staff',
  isActive: true,
  createdAt: '2026-12-06 10:00:00',
  updatedAt: '2026-12-06 10:00:00',
);

void main() {
  late _MockAdminOpsRepository repo;

  setUpAll(() {
    registerFallbackValue(
      const UpdateStoreSettingsInput(
        storeName: 'Tunas Mekar Jaya',
        originProvinceId: null,
        originCityId: null,
        originSubdistrictId: null,
        originLabel: null,
        protectivePackagingFee: 10000,
        whatsappNumber: '6281200000000',
        storeAddress: 'Cilacap',
      ),
    );
  });

  setUp(() {
    repo = _MockAdminOpsRepository();
  });

  test('AdminDashboardCubit loads summary & handles failure', () async {
    when(() => repo.getDashboardSummary())
        .thenAnswer((_) async => const ApiSuccess(_sampleSummary));
    final cubit = AdminDashboardCubit(repo);

    await cubit.loadSummary();
    expect(cubit.state, const AdminDashboardLoaded(_sampleSummary));

    when(() => repo.getDashboardSummary()).thenAnswer(
      (_) async => const ApiError(NetworkFailure(message: 'Offline')),
    );
    await cubit.loadSummary();
    expect(cubit.state, isA<AdminDashboardFailure>());
    await cubit.close();
  });

  test('AdminStoreSettingsCubit loads, saves, and clears feedback', () async {
    when(() => repo.getStoreSettings())
        .thenAnswer((_) async => const ApiSuccess(_sampleSettings));
    when(() => repo.updateStoreSettings(any()))
        .thenAnswer((_) async => const ApiSuccess(_sampleSettings));

    final cubit = AdminStoreSettingsCubit(repo);
    await cubit.loadSettings();
    expect(cubit.state.settings, _sampleSettings);

    await cubit.saveSettings(
      const UpdateStoreSettingsInput(
        storeName: 'Tunas Mekar Jaya',
        originProvinceId: 10,
        originCityId: 105,
        originSubdistrictId: 1450,
        originLabel: 'Cilacap Tengah',
        protectivePackagingFee: 10000,
        whatsappNumber: '6281200000000',
        storeAddress: 'Jl. Gatot Subroto No. 10, Cilacap',
      ),
    );
    expect(cubit.state.savedNotice, isNotNull);
    cubit.clearFeedback();
    expect(cubit.state.savedNotice, isNull);
    await cubit.close();
  });

  test('AdminStaffCubit prevents stale search & removes item on filter mismatch', () async {
    final slowFirst = Completer<ApiResult<AdminPaginatedStaff>>();
    var callCount = 0;
    when(
      () => repo.listStaff(
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        status: any(named: 'status'),
        search: any(named: 'search'),
      ),
    ).thenAnswer((_) {
      callCount++;
      if (callCount == 1) return slowFirst.future;
      return Future.value(
        const ApiSuccess(
          AdminPaginatedStaff(
            items: [_sampleStaff],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
    });

    final cubit = AdminStaffCubit(repo);
    final f1 = cubit.setSearch('lama');
    final f2 = cubit.setSearch('Budi');
    await f2;
    slowFirst.complete(
      const ApiSuccess(
        AdminPaginatedStaff(items: [], page: 1, perPage: 20, total: 0, totalPages: 0),
      ),
    );
    await f1;

    expect(cubit.state.staffList, hasLength(1));

    // Filter active lalu nonaktifkan -> item dihapus dari list aktif
    await cubit.setStatusFilter('active');
    when(() => repo.updateStaffStatus(7, isActive: false)).thenAnswer(
      (_) async => const ApiSuccess(
        AdminStaffUser(
          id: 7,
          name: 'Budi Santoso',
          email: 'budi@tunasmekarjaya.id',
          phone: '081299998888',
          role: 'staff',
          isActive: false,
          createdAt: '2026-12-06 10:00:00',
          updatedAt: '2026-12-06 10:05:00',
        ),
      ),
    );
    await cubit.toggleStaffStatus(_sampleStaff);
    expect(cubit.state.staffList, isEmpty);
    expect(cubit.state.mutationNotice, contains('dinonaktifkan'));

    cubit.clearMutationFeedback();
    expect(cubit.state.mutationNotice, isNull);
    await cubit.close();
  });
}
