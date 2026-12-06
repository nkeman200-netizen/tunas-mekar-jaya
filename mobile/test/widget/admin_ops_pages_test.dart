import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/pages/admin_staff_list_page.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/pages/admin_store_settings_page.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_dashboard_section.dart';

class _MockAdminOpsRepository extends Mock implements AdminOpsRepository {}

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

  testWidgets('AdminDashboardSection renders metrics & low-stock list', (tester) async {
    when(() => repo.getDashboardSummary()).thenAnswer(
      (_) async => const ApiSuccess(
        AdminDashboardSummary(
          todayOrdersCount: 5,
          pendingProcessOrdersCount: 2,
          pendingCancellationRequestsCount: 0,
          ordersModuleReady: true,
          activeProductsCount: 20,
          lowStockProductsCount: 1,
          archivedProductsCount: 3,
          activeStaffCount: 2,
          lowStockProducts: [
            AdminLowStockProduct(
              id: 1,
              name: 'Monstera Deliciosa',
              categoryName: 'Tanaman Hias Daun',
              stock: 3,
              price: 150000,
            ),
          ],
        ),
      ),
    );

    var openedCatalog = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BlocProvider(
            create: (_) => AdminDashboardCubit(repo)..loadSummary(),
            child: SingleChildScrollView(
              child: AdminDashboardSection(onOpenCatalog: () => openedCatalog = true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan Hari Ini'), findsOneWidget);
    expect(find.text('Monstera Deliciosa'), findsOneWidget);
    expect(find.text('Sisa 3'), findsOneWidget);

    await tester.tap(find.text('Kelola'));
    expect(openedCatalog, isTrue);
  });

  testWidgets('AdminStoreSettingsPage hydrates & saves settings', (tester) async {
    const settings = StoreSettings(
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
    when(() => repo.getStoreSettings())
        .thenAnswer((_) async => const ApiSuccess(settings));
    when(() => repo.updateStoreSettings(any()))
        .thenAnswer((_) async => const ApiSuccess(settings));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) => AdminStoreSettingsCubit(repo)..loadSettings(),
          child: const AdminStoreSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tunas Mekar Jaya'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('store_settings_save_btn')));
    await tester.tap(find.byKey(const Key('store_settings_save_btn')));
    await tester.pumpAndSettle();

    verify(() => repo.updateStoreSettings(any())).called(1);
    expect(find.text('Pengaturan toko berhasil disimpan.'), findsOneWidget);
  });

  testWidgets('AdminStaffListPage shows revocation confirmation before deactivating',
      (tester) async {
    const staff = AdminStaffUser(
      id: 7,
      name: 'Budi Santoso',
      email: 'budi@tunasmekarjaya.id',
      phone: '081299998888',
      role: 'staff',
      isActive: true,
      createdAt: '2026-12-06 10:00:00',
      updatedAt: '2026-12-06 10:00:00',
    );
    when(
      () => repo.listStaff(
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        status: any(named: 'status'),
        search: any(named: 'search'),
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        AdminPaginatedStaff(items: [staff], page: 1, perPage: 20, total: 1, totalPages: 1),
      ),
    );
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

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) => AdminStaffCubit(repo)..loadStaff(),
          child: const AdminStaffListPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsOneWidget);
    await tester.tap(find.text('Nonaktifkan'));
    await tester.pumpAndSettle();

    expect(find.text('Nonaktifkan Akun Karyawan'), findsOneWidget);
    await tester.tap(find.text('Nonaktifkan').last);
    await tester.pumpAndSettle();

    verify(() => repo.updateStaffStatus(7, isActive: false)).called(1);
  });
}
