import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_catalog_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';

class AdminCatalogRepositoryImpl implements AdminCatalogRepository {
  const AdminCatalogRepositoryImpl(this._remoteDataSource);

  final AdminCatalogRemoteDataSource _remoteDataSource;

  @override
  Future<ApiResult<List<AdminCategory>>> listCategories() =>
      guardApiCall(_remoteDataSource.listCategories);

  @override
  Future<ApiResult<AdminCategory>> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) =>
      guardApiCall(
        () => _remoteDataSource.createCategory(
          name: name,
          description: description,
          isActive: isActive,
        ),
      );

  @override
  Future<ApiResult<AdminCategory>> updateCategory(
    int id, {
    required String name,
    String? description,
    bool isActive = true,
  }) =>
      guardApiCall(
        () => _remoteDataSource.updateCategory(
          id,
          name: name,
          description: description,
          isActive: isActive,
        ),
      );

  @override
  Future<ApiResult<void>> deleteCategory(int id) =>
      guardApiCall(() => _remoteDataSource.deleteCategory(id));

  @override
  Future<ApiResult<AdminPaginatedProducts>> listProducts({
    int page = 1,
    int perPage = 20,
    String? search,
    int? categoryId,
    String status = 'all',
    bool lowStock = false,
  }) =>
      guardApiCall(
        () => _remoteDataSource.listProducts(
          page: page,
          perPage: perPage,
          search: search,
          categoryId: categoryId,
          status: status,
          lowStock: lowStock,
        ),
      );

  @override
  Future<ApiResult<AdminProduct>> getProductById(int id) =>
      guardApiCall(() => _remoteDataSource.getProductById(id));

  @override
  Future<ApiResult<AdminProduct>> createProduct(AdminProductUpsertInput input) =>
      guardApiCall(() => _remoteDataSource.createProduct(input));

  @override
  Future<ApiResult<AdminProduct>> updateProduct(int id, AdminProductUpsertInput input) =>
      guardApiCall(() => _remoteDataSource.updateProduct(id, input));

  @override
  Future<ApiResult<AdminProduct>> updateProductStock(int id, int stock) =>
      guardApiCall(() => _remoteDataSource.updateProductStock(id, stock));

  @override
  Future<ApiResult<AdminProduct>> archiveProduct(int id) =>
      guardApiCall(() => _remoteDataSource.archiveProduct(id));

  @override
  Future<ApiResult<AdminProduct>> restoreProduct(int id) =>
      guardApiCall(() => _remoteDataSource.restoreProduct(id));

  @override
  Future<ApiResult<AdminProductImage>> uploadProductImage(
    int productId, {
    required String filePath,
    required String fileName,
    bool isPrimary = false,
  }) =>
      guardApiCall(
        () => _remoteDataSource.uploadProductImage(
          productId,
          filePath: filePath,
          fileName: fileName,
          isPrimary: isPrimary,
        ),
      );

  @override
  Future<ApiResult<AdminProductImage>> setPrimaryProductImage(int productId, int imageId) =>
      guardApiCall(() => _remoteDataSource.setPrimaryProductImage(productId, imageId));

  @override
  Future<ApiResult<void>> deleteProductImage(int productId, int imageId) =>
      guardApiCall(() => _remoteDataSource.deleteProductImage(productId, imageId));
}
