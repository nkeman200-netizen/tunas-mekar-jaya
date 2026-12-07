import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';

int _intVal(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _nullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _boolVal(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is int) return v == 1;
  if (v is String) return v == '1' || v.toLowerCase() == 'true';
  return fallback;
}

List<ReviewImageItem> _parseReviewImages(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(ReviewImageModel.fromJson)
      .toList(growable: false);
}

class ReviewImageModel {
  const ReviewImageModel._();

  static ReviewImageItem fromJson(Map<String, dynamic> j) => ReviewImageItem(
        id: _intVal(j['id']),
        imageUrl: (j['image_url'] ?? '').toString(),
        sortOrder: _intVal(j['sort_order']),
      );
}

class PublicReviewModel {
  const PublicReviewModel._();

  static PublicReviewItem fromJson(Map<String, dynamic> j) => PublicReviewItem(
        id: _intVal(j['id']),
        productId: _intVal(j['product_id']),
        reviewerName: (j['reviewer_name'] ?? 'P***').toString(),
        rating: _intVal(j['rating']).clamp(1, 5),
        comment: j['comment']?.toString(),
        images: _parseReviewImages(j['images']),
        createdAt: j['created_at']?.toString(),
      );
}

class OrderItemReviewModel {
  const OrderItemReviewModel._();

  static OrderItemReview fromJson(Map<String, dynamic> j) => OrderItemReview(
        id: _intVal(j['id']),
        orderId: _intVal(j['order_id']),
        orderItemId: _intVal(j['order_item_id']),
        productId: _intVal(j['product_id']),
        rating: _intVal(j['rating']).clamp(1, 5),
        comment: j['comment']?.toString(),
        isHidden: _boolVal(j['is_hidden']),
        images: _parseReviewImages(j['images']),
        createdAt: j['created_at']?.toString(),
      );
}

class AdminReviewModel {
  const AdminReviewModel._();

  static AdminReviewItem fromJson(Map<String, dynamic> j) {
    final rawCust = j['customer'];
    final custMap = rawCust is Map<String, dynamic> ? rawCust : const <String, dynamic>{};

    return AdminReviewItem(
      id: _intVal(j['id']),
      orderId: _intVal(j['order_id']),
      orderCode: (j['order_code'] ?? '').toString(),
      orderItemId: _intVal(j['order_item_id']),
      productId: _intVal(j['product_id']),
      productName: (j['product_name'] ?? '').toString(),
      productSlug: (j['product_slug'] ?? '').toString(),
      customer: AdminReviewCustomer(
        id: _intVal(custMap['id']),
        name: (custMap['name'] ?? 'Pelanggan').toString(),
        email: (custMap['email'] ?? '').toString(),
      ),
      rating: _intVal(j['rating']).clamp(1, 5),
      comment: j['comment']?.toString(),
      isHidden: _boolVal(j['is_hidden']),
      hiddenReason: j['hidden_reason']?.toString(),
      hiddenBy: _nullableInt(j['hidden_by']),
      hiddenAt: j['hidden_at']?.toString(),
      images: _parseReviewImages(j['images']),
      createdAt: j['created_at']?.toString(),
      updatedAt: j['updated_at']?.toString(),
    );
  }
}

class PaginatedPublicReviewsModel {
  const PaginatedPublicReviewsModel._();

  static PaginatedReviewsResult<PublicReviewItem> fromJson(
    Map<String, dynamic> root,
  ) {
    final rawList = root['data'];
    final items = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(PublicReviewModel.fromJson)
            .toList(growable: false)
        : const <PublicReviewItem>[];
    final meta = root['meta'] is Map<String, dynamic>
        ? root['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedReviewsResult<PublicReviewItem>(
      items: items,
      page: _intVal(meta['page'], 1),
      perPage: _intVal(meta['perPage'], 15),
      total: _intVal(meta['total'], items.length),
      totalPages: _intVal(meta['totalPages'], items.isEmpty ? 0 : 1),
    );
  }
}

class PaginatedAdminReviewsModel {
  const PaginatedAdminReviewsModel._();

  static PaginatedReviewsResult<AdminReviewItem> fromJson(
    Map<String, dynamic> root,
  ) {
    final rawList = root['data'];
    final items = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(AdminReviewModel.fromJson)
            .toList(growable: false)
        : const <AdminReviewItem>[];
    final meta = root['meta'] is Map<String, dynamic>
        ? root['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedReviewsResult<AdminReviewItem>(
      items: items,
      page: _intVal(meta['page'], 1),
      perPage: _intVal(meta['perPage'], 20),
      total: _intVal(meta['total'], items.length),
      totalPages: _intVal(meta['totalPages'], items.isEmpty ? 0 : 1),
    );
  }
}
