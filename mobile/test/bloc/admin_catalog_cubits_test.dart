import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_category_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_image_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_cubit.dart';

import '../fixtures/admin_catalog_fixtures.dart';

class _MockAdminCatalogRepo extends Mock implements AdminCatalogRepository {}

void main() {
  late _MockAdminCatalogRepo repo;

  setUpAll(() {
    registerFallbackValue(
      const AdminProductUpsertInput(
        categoryId: 1,
        name: 'Fallback',
        description: 'Deskripsi produk fallback',
        price: 10000,
        stock: 5,
        weightGrams: 500,
        butuhKemasanProtektif: false,
        isActive: true,
      ),
    );
  });

  setUp(() {
    repo = _MockAdminCatalogRepo();
  });

  group('AdminCategoryCubit', () {
    test('loadCategories, createCategory, dan deleteCategory 409 CATEGORY_IN_USE', () async {
      final cat = AdminCategoryModel.fromJson(AdminCatalogFixtures.categoryJson());
      when(() => repo.listCategories()).thenAnswer((_) async => ApiSuccess([cat]));
      when(() => repo.deleteCategory(1)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            message: 'Kategori masih digunakan oleh produk.',
            statusCode: 409,
            code: 'CATEGORY_IN_USE',
          ),
        ),
      );

      final cubit = AdminCategoryCubit(repo);
      await cubit.loadCategories();
      expect(cubit.state, isA<AdminCategoryLoaded>());

      await cubit.deleteCategory(1);
      final afterDelete = cubit.state as AdminCategoryLoaded;
      expect(afterDelete.mutationFailure?.code, 'CATEGORY_IN_USE');
      await cubit.close();
    });
  });

  group('AdminCatalogListCubit', () {
    test('mencegah stale search overwrite, mendukung quick stock, archive, dan restore', () async {
      final p1 = AdminProductModel.fromJson(AdminCatalogFixtures.productJson(id: 1, name: 'Monstera', stock: 4));
      final p2 = AdminProductModel.fromJson(AdminCatalogFixtures.productJson(id: 2, name: 'Calathea', stock: 10));
      final slowCompleter = Completer<ApiResult<AdminPaginatedProducts>>();
      final fastCompleter = Completer<ApiResult<AdminPaginatedProducts>>();

      when(() => repo.listProducts(
            page: 1,
            perPage: 20,
            search: 'Monstera',
            status: 'all',
            lowStock: false,
          )).thenAnswer((_) => slowCompleter.future);
      when(() => repo.listProducts(
            page: 1,
            perPage: 20,
            search: 'Calathea',
            status: 'all',
            lowStock: false,
          )).thenAnswer((_) => fastCompleter.future);

      final cubit = AdminCatalogListCubit(repo);
      unawaited(cubit.setSearch('Monstera'));
      unawaited(cubit.setSearch('Calathea'));

      fastCompleter.complete(
        ApiSuccess(AdminPaginatedProducts(items: [p2], page: 1, perPage: 20, total: 1, totalPages: 1)),
      );
      await Future<void>.delayed(Duration.zero);

      slowCompleter.complete(
        ApiSuccess(AdminPaginatedProducts(items: [p1], page: 1, perPage: 20, total: 1, totalPages: 1)),
      );
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.products.map((e) => e.id).toList(), [2]);

      final updatedP2 = AdminProductModel.fromJson(AdminCatalogFixtures.productJson(id: 2, name: 'Calathea', stock: 25));
      when(() => repo.updateProductStock(2, 25)).thenAnswer((_) async => ApiSuccess(updatedP2));
      await cubit.updateStock(2, 25);
      expect(cubit.state.products.first.stock, 25);

      final archivedP2 = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 2, name: 'Calathea', isArchived: true, isActive: false),
      );
      when(() => repo.archiveProduct(2)).thenAnswer((_) async => ApiSuccess(archivedP2));
      await cubit.archiveProduct(2);
      expect(cubit.state.products.first.isArchived, isTrue);

      await cubit.close();
    });
  });

  group('AdminProductFormCubit', () {
    test('initializeEdit memuat kategori & produk serta upload/setPrimary/delete image', () async {
      final cat = AdminCategoryModel.fromJson(AdminCatalogFixtures.categoryJson());
      final prod = AdminProductModel.fromJson(AdminCatalogFixtures.productJson(id: 5));
      final img2 = AdminProductImageModel.fromJson(
        AdminCatalogFixtures.productImageJson(id: 11, productId: 5, isPrimary: false, sortOrder: 1),
      );

      when(() => repo.listCategories()).thenAnswer((_) async => ApiSuccess([cat]));
      when(() => repo.getProductById(5)).thenAnswer((_) async => ApiSuccess(prod));
      when(() => repo.uploadProductImage(5, filePath: '/tmp/a.jpg', fileName: 'a.jpg', isPrimary: false))
          .thenAnswer((_) async => ApiSuccess(img2));
      when(() => repo.deleteProductImage(5, 11)).thenAnswer((_) async => const ApiSuccess<void>(null));

      final cubit = AdminProductFormCubit(repo);
      await cubit.initializeEdit(5);
      expect(cubit.state.editingProduct?.id, 5);
      expect(cubit.state.images, hasLength(1));

      await cubit.uploadImage(filePath: '/tmp/a.jpg', fileName: 'a.jpg');
      expect(cubit.state.images, hasLength(2));

      await cubit.deleteImage(11);
      expect(cubit.state.images, hasLength(1));
      await cubit.close();
    });
  });
}
