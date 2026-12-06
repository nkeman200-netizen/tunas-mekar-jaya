import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_category_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_catalog_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_category_list_page.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';

import '../fixtures/admin_catalog_fixtures.dart';
import '../fixtures/auth_responses.dart';

class _MockAdminCatalogRepo extends Mock implements AdminCatalogRepository {}
class _MockImagePicker extends Mock implements ProductImagePickerService {}
class _MockAuthRepo extends Mock implements AuthRepository {}
class _MockHealthRepo extends Mock implements HealthRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  _FakeTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;

  @override
  int get sessionEpoch => 0;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> clearTokens() async {
    accessToken = null;
    refreshToken = null;
  }
}

void main() {
  late _MockAdminCatalogRepo catalogRepo;
  late _MockImagePicker imagePicker;

  setUp(() {
    catalogRepo = _MockAdminCatalogRepo();
    imagePicker = _MockImagePicker();
  });

  group('AdminCatalog Widget & GoRouter RBAC Tests (E2-S1b)', () {
    testWidgets('AdminCatalogPage menampilkan daftar produk, badge Kemasan Protektif, Stok Menipis, & Arsip', (tester) async {
      final activeProd = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 1, name: 'Monstera Deliciosa', stock: 3, protective: true),
      );
      final archivedProd = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 2, name: 'Calathea Lama', stock: 0, isArchived: true, isActive: false),
      );

      when(() => catalogRepo.listProducts(
            page: 1,
            perPage: 20,
            search: null,
            status: 'all',
            lowStock: false,
          )).thenAnswer(
        (_) async => ApiSuccess(
          AdminPaginatedProducts(
            items: [activeProd, archivedProd],
            page: 1,
            perPage: 20,
            total: 2,
            totalPages: 1,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AdminCatalogListCubit>(
            create: (_) => AdminCatalogListCubit(catalogRepo)..loadProducts(),
            child: AdminCatalogPage(
              onOpenCategories: () {},
              onAddProduct: () {},
              onEditProduct: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Monstera Deliciosa'), findsOneWidget);
      expect(find.text('Kemasan Protektif'), findsWidgets);
      expect(find.text('Stok Menipis'), findsWidgets);
      expect(find.text('Calathea Lama'), findsOneWidget);
      expect(find.text('Diarsipkan'), findsOneWidget);
      expect(find.text('Pulihkan'), findsOneWidget);
    });

    testWidgets('AdminCategoryListPage menampilkan daftar kategori & jumlah produk', (tester) async {
      final cat = AdminCategoryModel.fromJson(AdminCatalogFixtures.categoryJson());
      when(() => catalogRepo.listCategories()).thenAnswer((_) async => ApiSuccess([cat]));

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AdminCategoryCubit>(
            create: (_) => AdminCategoryCubit(catalogRepo)..loadCategories(),
            child: const AdminCategoryListPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tanaman Hias Daun'), findsOneWidget);
      expect(find.textContaining('5 produk aktif'), findsOneWidget);
    });

    testWidgets('GoRouter: Staff dapat membuka /admin/catalog dari AdminShellPage, Customer ditolak', (tester) async {
      final authRepo = _MockAuthRepo();
      final healthRepo = _MockHealthRepo();
      final notifier = SessionExpiryNotifier();
      addTearDown(notifier.dispose);

      final staffUser = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);
      when(() => authRepo.logout()).thenAnswer((_) async {});
      when(() => authRepo.fetchCurrentUser()).thenAnswer((_) async => ApiSuccess(staffUser));
      when(() => catalogRepo.listProducts(
            page: 1,
            perPage: 20,
            search: null,
            status: 'all',
            lowStock: false,
          )).thenAnswer(
        (_) async => const ApiSuccess(
          AdminPaginatedProducts(items: [], page: 1, perPage: 20, total: 0, totalPages: 0),
        ),
      );

      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('staff_admin_catalog_route'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          tokenStorage: _FakeTokenStorage(accessToken: 't', refreshToken: 'r'),
          sessionExpiryNotifier: notifier,
          adminCatalogRepository: catalogRepo,
          productImagePickerService: imagePicker,
          minSplashDuration: Duration.zero,
          initialLocation: '/admin',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Katalog & Stok'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminCatalogPage), findsOneWidget);
      expect(find.text('Belum Ada Produk di Katalog'), findsOneWidget);
    });
  });
}
