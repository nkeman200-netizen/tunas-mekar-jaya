import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_models.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';

class ReviewsRemoteDatasource {
  const ReviewsRemoteDatasource(this._dio);

  final Dio _dio;

  Future<PaginatedReviewsResult<PublicReviewItem>> getProductReviews({
    required String idOrSlug,
    int page = 1,
    int perPage = 15,
    int? rating,
    bool withPhotos = false,
  }) async {
    final encoded = Uri.encodeComponent(idOrSlug.trim());
    final res = await _dio.get<dynamic>(
      '/products/$encoded/reviews',
      queryParameters: <String, dynamic>{
        'page': page < 1 ? 1 : page,
        'per_page': perPage.clamp(1, 50),
        if (rating != null && rating >= 1 && rating <= 5) 'rating': rating,
        if (withPhotos) 'with_photos': 1,
      },
    );
    return PaginatedPublicReviewsModel.fromJson(_extractRootMap(res.data));
  }

  Future<OrderItemReview> submitOrderItemReview({
    required int orderId,
    required int orderItemId,
    required int rating,
    String? comment,
    List<PickedReviewPhoto> photos = const [],
  }) async {
    final trimmedComment = comment?.trim();
    final path = '/orders/$orderId/items/$orderItemId/review';

    final Response<dynamic> res;
    if (photos.isEmpty) {
      res = await _dio.post<dynamic>(
        path,
        data: <String, dynamic>{
          'rating': rating,
          if (trimmedComment != null && trimmedComment.isNotEmpty)
            'comment': trimmedComment,
        },
      );
    } else {
      final formData = FormData();
      formData.fields.add(MapEntry('rating', rating.toString()));
      if (trimmedComment != null && trimmedComment.isNotEmpty) {
        formData.fields.add(MapEntry('comment', trimmedComment));
      }
      for (final photo in photos) {
        final multipart = await MultipartFile.fromFile(
          photo.path,
          filename: photo.name,
        );
        formData.files.add(MapEntry('images[]', multipart));
      }
      res = await _dio.post<dynamic>(path, data: formData);
    }

    return OrderItemReviewModel.fromJson(_extractDataMap(res.data));
  }

  Future<PaginatedReviewsResult<AdminReviewItem>> getAdminReviews({
    int page = 1,
    int perPage = 20,
    AdminReviewVisibilityFilter visibility = AdminReviewVisibilityFilter.all,
    int? rating,
    int? productId,
    String? query,
  }) async {
    final rawQ = query?.trim();
    final cappedQ = rawQ != null && rawQ.isNotEmpty
        ? (rawQ.length > 100 ? rawQ.substring(0, 100) : rawQ)
        : null;

    final res = await _dio.get<dynamic>(
      '/admin/reviews',
      queryParameters: <String, dynamic>{
        'page': page < 1 ? 1 : page,
        'per_page': perPage.clamp(1, 50),
        if (visibility.queryValue != null) 'visibility': visibility.queryValue,
        if (rating != null && rating >= 1 && rating <= 5) 'rating': rating,
        if (productId != null && productId > 0) 'product_id': productId,
        'q': ?cappedQ,
      },
    );
    return PaginatedAdminReviewsModel.fromJson(_extractRootMap(res.data));
  }

  Future<AdminReviewItem> moderateReviewVisibility({
    required int reviewId,
    required bool isHidden,
    String? hiddenReason,
  }) async {
    final trimmedReason = hiddenReason?.trim();
    final res = await _dio.patch<dynamic>(
      '/admin/owner/reviews/$reviewId/visibility',
      data: <String, dynamic>{
        'is_hidden': isHidden,
        if (trimmedReason != null && trimmedReason.isNotEmpty)
          'hidden_reason': trimmedReason,
      },
    );
    return AdminReviewModel.fromJson(_extractDataMap(res.data));
  }

  Map<String, dynamic> _extractRootMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    throw const FormatException('Respons server tidak valid.');
  }

  Map<String, dynamic> _extractDataMap(dynamic raw) {
    final root = _extractRootMap(raw);
    final data = root['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const FormatException('Data respons server tidak valid.');
  }
}
