import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';

class ReviewsRepositoryImpl implements ReviewsRepository {
  const ReviewsRepositoryImpl(this._remote);

  final ReviewsRemoteDatasource _remote;

  @override
  Future<ApiResult<PaginatedReviewsResult<PublicReviewItem>>> getProductReviews({
    required String idOrSlug,
    int page = 1,
    int perPage = 15,
    int? rating,
    bool withPhotos = false,
  }) =>
      guardApiCall(
        () => _remote.getProductReviews(
          idOrSlug: idOrSlug,
          page: page,
          perPage: perPage,
          rating: rating,
          withPhotos: withPhotos,
        ),
      );

  @override
  Future<ApiResult<OrderItemReview>> submitOrderItemReview({
    required int orderId,
    required int orderItemId,
    required int rating,
    String? comment,
    List<PickedReviewPhoto> photos = const [],
  }) =>
      guardApiCall(
        () => _remote.submitOrderItemReview(
          orderId: orderId,
          orderItemId: orderItemId,
          rating: rating,
          comment: comment,
          photos: photos,
        ),
      );

  @override
  Future<ApiResult<PaginatedReviewsResult<AdminReviewItem>>> getAdminReviews({
    int page = 1,
    int perPage = 20,
    AdminReviewVisibilityFilter visibility = AdminReviewVisibilityFilter.all,
    int? rating,
    int? productId,
    String? query,
  }) =>
      guardApiCall(
        () => _remote.getAdminReviews(
          page: page,
          perPage: perPage,
          visibility: visibility,
          rating: rating,
          productId: productId,
          query: query,
        ),
      );

  @override
  Future<ApiResult<AdminReviewItem>> moderateReviewVisibility({
    required int reviewId,
    required bool isHidden,
    String? hiddenReason,
  }) =>
      guardApiCall(
        () => _remote.moderateReviewVisibility(
          reviewId: reviewId,
          isHidden: isHidden,
          hiddenReason: hiddenReason,
        ),
      );
}
