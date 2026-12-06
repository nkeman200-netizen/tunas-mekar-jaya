import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

class StorefrontRepositoryImpl implements StorefrontRepository {
  const StorefrontRepositoryImpl(this._datasource);

  final StorefrontRemoteDatasource _datasource;

  @override
  Future<ApiResult<StorefrontHighlights>> getHighlights() =>
      guardApiCall(_datasource.getHighlights);

  @override
  Future<ApiResult<StorefrontPaginatedProducts>> listProducts(
    StorefrontFilterQuery query, {
    int page = 1,
    int perPage = 20,
  }) =>
      guardApiCall(
        () => _datasource.listProducts(query, page: page, perPage: perPage),
      );

  @override
  Future<ApiResult<StorefrontProductDetail>> getProductDetail(String idOrSlug) =>
      guardApiCall(() => _datasource.getProductDetail(idOrSlug));

  @override
  Future<ApiResult<StorefrontPaginatedProducts>> listFavorites({
    int page = 1,
    int perPage = 20,
  }) =>
      guardApiCall(
        () => _datasource.listFavorites(page: page, perPage: perPage),
      );

  @override
  Future<ApiResult<bool>> addFavorite(int productId) =>
      guardApiCall(() => _datasource.addFavorite(productId));

  @override
  Future<ApiResult<bool>> removeFavorite(int productId) =>
      guardApiCall(() => _datasource.removeFavorite(productId));
}
