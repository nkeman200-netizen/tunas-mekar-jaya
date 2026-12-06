import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

class PaginatedOrdersResultModel {
  const PaginatedOrdersResultModel._();

  static PaginatedOrdersResult fromJson(Map<String, dynamic> root) {
    final rawData = root['data'];
    if (rawData != null && rawData is! List<dynamic>) {
      throw const FormatException('Data daftar pesanan tidak valid.');
    }
    final List<dynamic> rawItems =
        rawData is List<dynamic> ? rawData : const <dynamic>[];
    final meta = root['meta'] is Map<String, dynamic>
        ? root['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedOrdersResult(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OrderModel.fromJson)
          .toList(growable: false),
      page: (meta['page'] as num?)?.toInt() ?? 1,
      perPage: (meta['perPage'] as num?)?.toInt() ?? 20,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
}

class BuyAgainResultModel {
  const BuyAgainResultModel._();

  static BuyAgainResult fromJson(Map<String, dynamic> data) {
    final rawAdded = (data['added_items'] as List<dynamic>?) ?? const [];
    final rawSkipped = (data['skipped_items'] as List<dynamic>?) ?? const [];
    final rawCart = data['cart'];

    return BuyAgainResult(
      addedItems: rawAdded
          .whereType<Map<String, dynamic>>()
          .map(
            (e) => BuyAgainAddedItem(
              productId: (e['product_id'] as num?)?.toInt() ?? 0,
              productName: (e['product_name'] as String?) ?? '',
              quantityRequested: (e['quantity_requested'] as num?)?.toInt() ?? 0,
              quantityAdded: (e['quantity_added'] as num?)?.toInt() ?? 0,
              cartQuantity: (e['cart_quantity'] as num?)?.toInt() ?? 0,
              capped: (e['capped'] as bool?) ?? false,
            ),
          )
          .toList(growable: false),
      skippedItems: rawSkipped
          .whereType<Map<String, dynamic>>()
          .map(
            (e) => BuyAgainSkippedItem(
              productId: (e['product_id'] as num?)?.toInt() ?? 0,
              productName: (e['product_name'] as String?) ?? '',
              quantityRequested: (e['quantity_requested'] as num?)?.toInt() ?? 0,
              reasonCode: (e['reason_code'] as String?) ?? '',
              reason: (e['reason'] as String?) ?? '',
            ),
          )
          .toList(growable: false),
      cart: rawCart is Map<String, dynamic>
          ? CartModel.fromJson(rawCart)
          : throw const FormatException('Payload cart tidak valid.'),
    );
  }
}
