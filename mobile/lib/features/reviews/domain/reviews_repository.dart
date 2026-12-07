import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';

abstract class ReviewsRepository {
  Future<ApiResult<PaginatedReviewsResult<PublicReviewItem>>> getProductReviews({
    required String idOrSlug,
    int page = 1,
    int perPage = 15,
    int? rating,
    bool withPhotos = false,
  });

  Future<ApiResult<OrderItemReview>> submitOrderItemReview({
    required int orderId,
    required int orderItemId,
    required int rating,
    String? comment,
    List<PickedReviewPhoto> photos = const [],
  });

  Future<ApiResult<PaginatedReviewsResult<AdminReviewItem>>> getAdminReviews({
    int page = 1,
    int perPage = 20,
    AdminReviewVisibilityFilter visibility = AdminReviewVisibilityFilter.all,
    int? rating,
    int? productId,
    String? query,
  });

  Future<ApiResult<AdminReviewItem>> moderateReviewVisibility({
    required int reviewId,
    required bool isHidden,
    String? hiddenReason,
  });
}
