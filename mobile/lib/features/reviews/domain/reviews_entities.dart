import 'package:equatable/equatable.dart';

class ReviewImageItem extends Equatable {
  const ReviewImageItem({
    required this.id,
    required this.imageUrl,
    required this.sortOrder,
  });

  final int id;
  final String imageUrl;
  final int sortOrder;

  @override
  List<Object?> get props => [id, imageUrl, sortOrder];
}

class PublicReviewItem extends Equatable {
  const PublicReviewItem({
    required this.id,
    required this.productId,
    required this.reviewerName,
    required this.rating,
    required this.comment,
    required this.images,
    required this.createdAt,
  });

  final int id;
  final int productId;
  final String reviewerName;
  final int rating;
  final String? comment;
  final List<ReviewImageItem> images;
  final String? createdAt;

  @override
  List<Object?> get props => [
        id,
        productId,
        reviewerName,
        rating,
        comment,
        images,
        createdAt,
      ];
}

class OrderItemReview extends Equatable {
  const OrderItemReview({
    required this.id,
    required this.orderId,
    required this.orderItemId,
    required this.productId,
    required this.rating,
    required this.comment,
    required this.isHidden,
    required this.images,
    required this.createdAt,
  });

  final int id;
  final int orderId;
  final int orderItemId;
  final int productId;
  final int rating;
  final String? comment;
  final bool isHidden;
  final List<ReviewImageItem> images;
  final String? createdAt;

  @override
  List<Object?> get props => [
        id,
        orderId,
        orderItemId,
        productId,
        rating,
        comment,
        isHidden,
        images,
        createdAt,
      ];
}

class AdminReviewCustomer extends Equatable {
  const AdminReviewCustomer({
    required this.id,
    required this.name,
    required this.email,
  });

  final int id;
  final String name;
  final String email;

  @override
  List<Object?> get props => [id, name, email];
}

class AdminReviewItem extends Equatable {
  const AdminReviewItem({
    required this.id,
    required this.orderId,
    required this.orderCode,
    required this.orderItemId,
    required this.productId,
    required this.productName,
    required this.productSlug,
    required this.customer,
    required this.rating,
    required this.comment,
    required this.isHidden,
    required this.hiddenReason,
    required this.hiddenBy,
    required this.hiddenAt,
    required this.images,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int orderId;
  final String orderCode;
  final int orderItemId;
  final int productId;
  final String productName;
  final String productSlug;
  final AdminReviewCustomer customer;
  final int rating;
  final String? comment;
  final bool isHidden;
  final String? hiddenReason;
  final int? hiddenBy;
  final String? hiddenAt;
  final List<ReviewImageItem> images;
  final String? createdAt;
  final String? updatedAt;

  @override
  List<Object?> get props => [
        id,
        orderId,
        orderCode,
        orderItemId,
        productId,
        productName,
        productSlug,
        customer,
        rating,
        comment,
        isHidden,
        hiddenReason,
        hiddenBy,
        hiddenAt,
        images,
        createdAt,
        updatedAt,
      ];
}

enum AdminReviewVisibilityFilter {
  all,
  visible,
  hidden;

  String? get queryValue => switch (this) {
        AdminReviewVisibilityFilter.all => null,
        AdminReviewVisibilityFilter.visible => 'visible',
        AdminReviewVisibilityFilter.hidden => 'hidden',
      };
}

class PaginatedReviewsResult<T> extends Equatable {
  const PaginatedReviewsResult({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}
