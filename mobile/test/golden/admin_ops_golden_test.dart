import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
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
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';

import '../helpers/golden_test_helper.dart';

class _MockAdminOpsRepository extends Mock implements AdminOpsRepository {}

Future<void> _pumpGolden(WidgetTester tester, Widget home) async {
  configureGoldenViewport(tester);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late _MockAdminOpsRepository repo;

  setUpAll(() async {
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockAdminOpsRepository();
  });

  group('E2-S2b Admin Ops Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: 01 AdminDashboard loaded on AdminShellPage', (tester) async {
      when(() => repo.getDashboardSummary()).thenAnswer(
        (_) async => const ApiSuccess(
          AdminDashboardSummary(
            todayOrdersCount: 4,
            pendingProcessOrdersCount: 2,
            pendingCancellationRequestsCount: 0,
            ordersModuleReady: false,
            activeProductsCount: 28,
            lowStockProductsCount: 2,
            archivedProductsCount: 3,
            activeStaffCount: 2,
            lowStockProducts: [
              AdminLowStockProduct(
                id: 1,
                name: 'Monstera Deliciosa Variegata',
                categoryName: 'Tanaman Hias Daun',
                stock: 2,
                price: 185000,
              ),
              AdminLowStockProduct(
                id: 2,
                name: 'Aglaonema Red Anjamani',
                categoryName: 'Tanaman Hias Daun',
                stock: 4,
                price: 95000,
              ),
            ],
          ),
        ),
      );

      await _pumpGolden(
        tester,
        AdminShellPage(
          user: AuthUser(
            id: 1,
            name: 'Sofyan Pemilik',
            email: 'owner@tunasmekarjaya.id',
            phone: '081200000000',
            role: AuthUserRole.owner,
            isActive: true,
            createdAt: '2026-12-01 08:00:00',
          ),
          currentPath: AppRoutes.admin,
          dashboardSection: BlocProvider(
            create: (_) => AdminDashboardCubit(repo)..loadSummary(),
            child: AdminDashboardSection(onOpenCatalog: () {}),
          ),
          onSelectModule: (_) {},
          onChangePassword: () {},
          onLogout: () {},
        ),
      );

      await expectLater(
        find.byType(AdminShellPage),
        matchesGoldenFile('goldens/admin_dashboard_loaded.png'),
      );
    });

    testWidgets('golden: 02 AdminStoreSettingsPage loaded', (tester) async {
      when(() => repo.getStoreSettings()).thenAnswer(
        (_) async => const ApiSuccess(
          StoreSettings(
            id: 1,
            storeName: 'Tunas Mekar Jaya',
            originProvinceId: 10,
            originCityId: 105,
            originSubdistrictId: 1450,
            originLabel: 'Cilacap Tengah, Kab. Cilacap, Jawa Tengah',
            protectivePackagingFee: 10000,
            whatsappNumber: '6281200000000',
            storeAddress: 'Jl. Gatot Subroto No. 10, Cilacap Tengah',
            updatedAt: '2026-12-06 16:00:00',
          ),
        ),
      );

      await _pumpGolden(
        tester,
        BlocProvider(
          create: (_) => AdminStoreSettingsCubit(repo)..loadSettings(),
          child: const AdminStoreSettingsPage(),
        ),
      );

      await expectLater(
        find.byType(AdminStoreSettingsPage),
        matchesGoldenFile('goldens/admin_store_settings_loaded.png'),
      );
    });

    testWidgets('golden: 03 AdminStaffListPage loaded', (tester) async {
      when(
        () => repo.listStaff(
          page: any(named: 'page'),
          perPage: any(named: 'perPage'),
          status: any(named: 'status'),
          search: any(named: 'search'),
        ),
      ).thenAnswer(
        (_) async => const ApiSuccess(
          AdminPaginatedStaff(
            items: [
              AdminStaffUser(
                id: 7,
                name: 'Budi Santoso',
                email: 'budi.staff@tunasmekarjaya.id',
                phone: '081299998888',
                role: 'staff',
                isActive: true,
                createdAt: '2026-12-06 10:00:00',
                updatedAt: '2026-12-06 10:00:00',
              ),
              AdminStaffUser(
                id: 8,
                name: 'Rina Kartika',
                email: 'rina.staff@tunasmekarjaya.id',
                phone: '081355556666',
                role: 'staff',
                isActive: false,
                createdAt: '2026-12-05 10:00:00',
                updatedAt: '2026-12-06 08:00:00',
              ),
            ],
            page: 1,
            perPage: 20,
            total: 2,
            totalPages: 1,
          ),
        ),
      );

      await _pumpGolden(
        tester,
        BlocProvider(
          create: (_) => AdminStaffCubit(repo)..loadStaff(),
          child: const AdminStaffListPage(),
        ),
      );

      await expectLater(
        find.byType(AdminStaffListPage),
        matchesGoldenFile('goldens/admin_staff_list_loaded.png'),
      );
    });
  });
}
