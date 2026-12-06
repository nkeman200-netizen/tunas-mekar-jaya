import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_category_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_image_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';

class AdminCatalogRemoteDataSource {
  const AdminCatalogRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<AdminCategoryModel>> listCategories() async {
    final response = await _dio.get<Map<String, dynamic>>('/admin/categories');
    final raw = response.data?['data'];
    if (raw is! List) {
      throw const FormatException('Respons /admin/categories tidak memuat array data.');
    }
    return raw.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Elemen kategori bukan objek JSON.');
      }
      return AdminCategoryModel.fromJson(item);
    }).toList(growable: false);
  }

  Future<AdminCategoryModel> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final trimmedDesc = description?.trim();
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/categories',
      data: {
        'name': name.trim(),
        'description':
            (trimmedDesc == null || trimmedDesc.isEmpty) ? null : trimmedDesc,
        'is_active': isActive,
      },
    );
    return _parseCategoryData(response.data, '/admin/categories');
  }

  Future<AdminCategoryModel> updateCategory(
    int id, {
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final trimmedDesc = description?.trim();
    final response = await _dio.put<Map<String, dynamic>>(
      '/admin/categories/$id',
      data: {
        'name': name.trim(),
        'description':
            (trimmedDesc == null || trimmedDesc.isEmpty) ? null : trimmedDesc,
        'is_active': isActive,
      },
    );
    return _parseCategoryData(response.data, '/admin/categories/$id');
  }

  Future<void> deleteCategory(int id) async {
    await _dio.delete<Map<String, dynamic>>('/admin/categories/$id');
  }

  Future<AdminPaginatedProducts> listProducts({
    int page = 1,
    int perPage = 20,
    String? search,
    int? categoryId,
    String status = 'all',
    bool lowStock = false,
  }) async {
    final trimmedSearch = search?.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      '/admin/products',
      queryParameters: {
        'page': page,
        'per_page': perPage,
        'status': status,
        'low_stock': lowStock ? 'true' : 'false',
        if (trimmedSearch != null && trimmedSearch.isNotEmpty)
          'search': trimmedSearch,
        'category_id': ?categoryId,
      },
    );
    final raw = response.data?['data'];
    final meta = response.data?['meta'];
    if (raw is! List || meta is! Map<String, dynamic>) {
      throw const FormatException('Respons /admin/products tidak valid.');
    }

    final items = raw.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Elemen produk bukan objek JSON.');
      }
      return AdminProductModel.fromJson(item);
    }).toList(growable: false);

    return AdminPaginatedProducts(
      items: items,
      page: (meta['page'] is int) ? meta['page'] as int : page,
      perPage: (meta['perPage'] is int) ? meta['perPage'] as int : perPage,
      total: (meta['total'] is int) ? meta['total'] as int : items.length,
      totalPages: (meta['totalPages'] is int) ? meta['totalPages'] as int : 1,
    );
  }

  Future<AdminProductModel> getProductById(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/admin/products/$id');
    return _parseProductData(response.data, '/admin/products/$id');
  }

  Future<AdminProductModel> createProduct(AdminProductUpsertInput input) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/products',
      data: input.toJson(),
    );
    return _parseProductData(response.data, '/admin/products');
  }

  Future<AdminProductModel> updateProduct(int id, AdminProductUpsertInput input) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/admin/products/$id',
      data: input.toJson(),
    );
    return _parseProductData(response.data, '/admin/products/$id');
  }

  Future<AdminProductModel> updateProductStock(int id, int stock) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/admin/products/$id/stock',
      data: {'stock': stock},
    );
    return _parseProductData(response.data, '/admin/products/$id/stock');
  }

  Future<AdminProductModel> archiveProduct(int id) async {
    final response = await _dio.delete<Map<String, dynamic>>('/admin/products/$id');
    return _parseProductData(response.data, '/admin/products/$id');
  }

  Future<AdminProductModel> restoreProduct(int id) async {
    final response = await _dio.post<Map<String, dynamic>>('/admin/products/$id/restore');
    return _parseProductData(response.data, '/admin/products/$id/restore');
  }

  Future<AdminProductImageModel> uploadProductImage(
    int productId, {
    required String filePath,
    required String fileName,
    bool isPrimary = false,
  }) async {
    final formData = FormData.fromMap({
      'image': await MultipartFile.fromFile(filePath, filename: fileName),
      'is_primary': isPrimary ? 'true' : 'false',
    });
    final response = await _dio.post<Map<String, dynamic>>(
      '/admin/products/$productId/images',
      data: formData,
    );
    return _parseImageData(response.data, '/admin/products/$productId/images');
  }

  Future<AdminProductImageModel> setPrimaryProductImage(int productId, int imageId) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/admin/products/$productId/images/$imageId/primary',
    );
    return _parseImageData(response.data, '/admin/products/$productId/images/$imageId/primary');
  }

  Future<void> deleteProductImage(int productId, int imageId) async {
    await _dio.delete<Map<String, dynamic>>('/admin/products/$productId/images/$imageId');
  }

  AdminCategoryModel _parseCategoryData(Map<String, dynamic>? body, String path) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw FormatException('Respons $path tidak memuat objek data.');
    }
    return AdminCategoryModel.fromJson(data);
  }

  AdminProductModel _parseProductData(Map<String, dynamic>? body, String path) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw FormatException('Respons $path tidak memuat objek data.');
    }
    return AdminProductModel.fromJson(data);
  }

  AdminProductImageModel _parseImageData(Map<String, dynamic>? body, String path) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw FormatException('Respons $path tidak memuat objek data.');
    }
    return AdminProductImageModel.fromJson(data);
  }
}
