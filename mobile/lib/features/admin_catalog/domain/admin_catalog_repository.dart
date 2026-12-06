import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';

abstract class AdminCatalogRepository {
  Future<ApiResult<List<AdminCategory>>> listCategories();

  Future<ApiResult<AdminCategory>> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  });

  Future<ApiResult<AdminCategory>> updateCategory(
    int id, {
    required String name,
    String? description,
    bool isActive = true,
  });

  Future<ApiResult<void>> deleteCategory(int id);

  Future<ApiResult<AdminPaginatedProducts>> listProducts({
    int page = 1,
    int perPage = 20,
    String? search,
    int? categoryId,
    String status = 'all',
    bool lowStock = false,
  });

  Future<ApiResult<AdminProduct>> getProductById(int id);

  Future<ApiResult<AdminProduct>> createProduct(AdminProductUpsertInput input);

  Future<ApiResult<AdminProduct>> updateProduct(int id, AdminProductUpsertInput input);

  Future<ApiResult<AdminProduct>> updateProductStock(int id, int stock);

  Future<ApiResult<AdminProduct>> archiveProduct(int id);

  Future<ApiResult<AdminProduct>> restoreProduct(int id);

  Future<ApiResult<AdminProductImage>> uploadProductImage(
    int productId, {
    required String filePath,
    required String fileName,
    bool isPrimary = false,
  });

  Future<ApiResult<AdminProductImage>> setPrimaryProductImage(int productId, int imageId);

  Future<ApiResult<void>> deleteProductImage(int productId, int imageId);
}
