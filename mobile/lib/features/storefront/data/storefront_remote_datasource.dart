import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_models.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

class StorefrontRemoteDatasource {
  const StorefrontRemoteDatasource(this._dio);

  final Dio _dio;

  Future<StorefrontHighlights> getHighlights() async {
    final res = await _dio.get<Map<String, dynamic>>('/products/highlights');
    return storefrontHighlightsFromJson(_requireMap(res.data));
  }

  Future<StorefrontPaginatedProducts> listProducts(
    StorefrontFilterQuery query, {
    int page = 1,
    int perPage = 20,
  }) async {
    final params = <String, dynamic>{
      'page': page,
      'per_page': perPage,
      'sort': query.sort,
    };
    if (query.search.trim().isNotEmpty) {
      params['search'] = query.search.trim();
    }
    if (query.categoryId != null) {
      params['category_id'] = query.categoryId;
    }
    if (query.growingMedium != null && query.growingMedium!.trim().isNotEmpty) {
      params['growing_medium'] = query.growingMedium!.trim();
    }
    if (query.minPrice != null) {
      params['min_price'] = query.minPrice;
    }
    if (query.maxPrice != null) {
      params['max_price'] = query.maxPrice;
    }

    final res = await _dio.get<Map<String, dynamic>>(
      '/products',
      queryParameters: params,
    );
    return _parsePaginated(res.data, page, perPage);
  }

  Future<StorefrontProductDetail> getProductDetail(String idOrSlug) async {
    final res = await _dio.get<Map<String, dynamic>>('/products/$idOrSlug');
    return storefrontProductDetailFromJson(_requireMap(res.data));
  }

  Future<StorefrontPaginatedProducts> listFavorites({
    int page = 1,
    int perPage = 20,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/favorites',
      queryParameters: {'page': page, 'per_page': perPage},
    );
    return _parsePaginated(res.data, page, perPage);
  }

  Future<bool> addFavorite(int productId) async {
    final res = await _dio.post<Map<String, dynamic>>('/favorites/$productId');
    final data = _requireMap(res.data);
    return data['is_favorited'] == true;
  }

  Future<bool> removeFavorite(int productId) async {
    final res = await _dio.delete<Map<String, dynamic>>('/favorites/$productId');
    final data = _requireMap(res.data);
    return data['is_favorited'] == true;
  }

  Map<String, dynamic> _requireMap(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerFailure(message: 'Format respons server tidak valid.');
    }
    return data;
  }

  StorefrontPaginatedProducts _parsePaginated(
    Map<String, dynamic>? body,
    int fallbackPage,
    int fallbackPerPage,
  ) {
    final rawList = body?['data'];
    final rawMeta = body?['meta'];
    if (rawList is! List || rawMeta is! Map<String, dynamic>) {
      throw const ServerFailure(message: 'Format respons daftar produk tidak valid.');
    }
    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(storefrontProductFromJson)
        .toList(growable: false);
    return StorefrontPaginatedProducts(
      items: items,
      page: (rawMeta['page'] as num?)?.toInt() ?? fallbackPage,
      perPage: (rawMeta['perPage'] as num?)?.toInt() ?? fallbackPerPage,
      total: (rawMeta['total'] as num?)?.toInt() ?? items.length,
      totalPages: (rawMeta['totalPages'] as num?)?.toInt() ?? 1,
    );
  }
}
