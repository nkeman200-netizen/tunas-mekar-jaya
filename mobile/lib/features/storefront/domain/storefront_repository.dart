import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

abstract class StorefrontRepository {
  Future<ApiResult<StorefrontHighlights>> getHighlights();

  Future<ApiResult<StorefrontPaginatedProducts>> listProducts(
    StorefrontFilterQuery query, {
    int page = 1,
    int perPage = 20,
  });

  Future<ApiResult<StorefrontProductDetail>> getProductDetail(String idOrSlug);

  Future<ApiResult<StorefrontPaginatedProducts>> listFavorites({
    int page = 1,
    int perPage = 20,
  });

  Future<ApiResult<bool>> addFavorite(int productId);

  Future<ApiResult<bool>> removeFavorite(int productId);
}
