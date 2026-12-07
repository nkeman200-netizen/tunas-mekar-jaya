import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_models.dart';

int _requireInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) {
    return value.toInt();
  }
  throw FormatException('Field "$key" wajib berupa angka.', json);
}

int _optionalInt(Map<String, dynamic> json, String key, [int fallback = 0]) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is num) {
    return value.toInt();
  }
  throw FormatException('Field "$key" harus berupa angka.', json);
}

class CartItemModel {
  const CartItemModel._();

  static CartItem fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: _requireInt(json, 'id'),
      productId: _requireInt(json, 'product_id'),
      productName: (json['product_name'] as String?) ?? '',
      productSlug: (json['product_slug'] as String?) ?? '',
      productImageUrl: json['product_image_url'] as String?,
      unitPrice: _requireInt(json, 'unit_price'),
      stock: _requireInt(json, 'stock'),
      weightGrams: _requireInt(json, 'weight_grams'),
      butuhKemasanProtektif:
          (json['butuh_kemasan_protektif'] as bool?) ?? false,
      quantity: _requireInt(json, 'quantity'),
      lineSubtotal: _requireInt(json, 'line_subtotal'),
      isAvailable: (json['is_available'] as bool?) ?? false,
    );
  }
}

class CartModel {
  const CartModel._();

  static CartSummary fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    return CartSummary(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(CartItemModel.fromJson)
          .toList(growable: false),
      totalItems: _requireInt(json, 'total_items'),
      totalQuantity: _requireInt(json, 'total_quantity'),
      subtotal: _requireInt(json, 'subtotal'),
    );
  }
}

class ShippingRateModel {
  const ShippingRateModel._();

  static ShippingRateOption fromJson(Map<String, dynamic> json) {
    return ShippingRateOption(
      courierCode: (json['courier_code'] as String?) ?? '',
      courierName: (json['courier_name'] as String?) ?? '',
      service: (json['service'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      cost: _requireInt(json, 'cost'),
      etd: (json['etd'] as String?) ?? '',
    );
  }
}

class ShippingRatesResponseModel {
  const ShippingRatesResponseModel._();

  static ShippingRatesResponse fromJson(Map<String, dynamic> json) {
    final rawRates = (json['rates'] as List<dynamic>?) ?? const [];
    return ShippingRatesResponse(
      originSubdistrictId: _requireInt(json, 'origin_subdistrict_id'),
      destinationSubdistrictId: _requireInt(json, 'destination_subdistrict_id'),
      totalWeightGrams: _requireInt(json, 'total_weight_grams'),
      protectivePackagingUnitCount:
          _requireInt(json, 'protective_packaging_unit_count'),
      protectivePackagingFee: _requireInt(json, 'protective_packaging_fee'),
      rates: rawRates
          .whereType<Map<String, dynamic>>()
          .map(ShippingRateModel.fromJson)
          .toList(growable: false),
    );
  }
}

class OrderShippingAddressModel {
  const OrderShippingAddressModel._();

  static OrderShippingAddress fromJson(Map<String, dynamic> json) {
    return OrderShippingAddress(
      recipientName: (json['recipient_name'] as String?) ?? '',
      recipientPhone: (json['recipient_phone'] as String?) ?? '',
      provinceId: (json['province_id'] as num?)?.toInt(),
      provinceName: json['province_name'] as String?,
      cityId: (json['city_id'] as num?)?.toInt(),
      cityName: json['city_name'] as String?,
      subdistrictId: (json['subdistrict_id'] as num?)?.toInt(),
      subdistrictName: json['subdistrict_name'] as String?,
      postalCode: json['postal_code'] as String?,
      fullAddress: (json['full_address'] as String?) ?? '',
    );
  }
}

class OrderItemModel {
  const OrderItemModel._();

  static OrderItemSummary fromJson(Map<String, dynamic> json) {
    return OrderItemSummary(
      id: _requireInt(json, 'id'),
      productId: _requireInt(json, 'product_id'),
      productName: (json['product_name'] as String?) ?? '',
      productSlug: (json['product_slug'] as String?) ?? '',
      productImageUrl: json['product_image_url'] as String?,
      unitPrice: _requireInt(json, 'unit_price'),
      weightGrams: _requireInt(json, 'weight_grams'),
      butuhKemasanProtektif:
          (json['butuh_kemasan_protektif'] as bool?) ?? false,
      packagingFeePerUnit: _optionalInt(json, 'packaging_fee_per_unit'),
      quantity: _requireInt(json, 'quantity'),
      lineSubtotal: _requireInt(json, 'line_subtotal'),
      linePackagingFee: _optionalInt(json, 'line_packaging_fee'),
      review: json['review'] is Map<String, dynamic>
          ? OrderItemReviewModel.fromJson(json['review'] as Map<String, dynamic>)
          : null,
    );
  }
}

class OrderCustomerModel {
  const OrderCustomerModel._();

  static OrderCustomerSummary fromJson(Map<String, dynamic> json) {
    return OrderCustomerSummary(
      id: _requireInt(json, 'id'),
      name: (json['name'] as String?) ?? 'Pelanggan',
      email: (json['email'] as String?) ?? '',
      phone: json['phone'] as String?,
    );
  }
}

class OrderModel {
  const OrderModel._();

  static OrderSummary fromJson(Map<String, dynamic> json) {
    final rawAddress = json['shipping_address'];
    final rawCustomer = json['customer'];
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];

    return OrderSummary(
      id: _requireInt(json, 'id'),
      orderCode: (json['order_code'] as String?) ?? '',
      midtransOrderId: json['midtrans_order_id'] as String?,
      paymentAttempt: _optionalInt(json, 'payment_attempt'),
      userId: _requireInt(json, 'user_id'),
      fulfillmentMethod: (json['fulfillment_method'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      paymentStatus: (json['payment_status'] as String?) ?? '',
      refundStatus: json['refund_status'] as String?,
      subtotal: _requireInt(json, 'subtotal'),
      shippingCost: _requireInt(json, 'shipping_cost'),
      protectivePackagingFee: _requireInt(json, 'protective_packaging_fee'),
      discountAmount: _optionalInt(json, 'discount_amount'),
      voucherCode: json['voucher_code'] as String?,
      totalAmount: _requireInt(json, 'total_amount'),
      totalWeightGrams: _optionalInt(json, 'total_weight_grams'),
      courierCode: json['courier_code'] as String?,
      courierName: json['courier_name'] as String?,
      courierService: json['courier_service'] as String?,
      courierEtd: json['courier_etd'] as String?,
      trackingNumber: json['tracking_number'] as String?,
      shippingAddress: rawAddress is Map<String, dynamic>
          ? OrderShippingAddressModel.fromJson(rawAddress)
          : null,
      handlingNotes: json['handling_notes'] as String?,
      snapToken: json['snap_token'] as String?,
      snapRedirectUrl: json['snap_redirect_url'] as String?,
      paymentType: json['payment_type'] as String?,
      expiresAt: json['expires_at'] as String?,
      paidAt: json['paid_at'] as String?,
      shippedAt: json['shipped_at'] as String?,
      completedAt: json['completed_at'] as String?,
      cancelledAt: json['cancelled_at'] as String?,
      cancellationReason: json['cancellation_reason'] as String?,
      cancellationRequestedAt: json['cancellation_requested_at'] as String?,
      cancellationReviewedBy: json['cancellation_reviewed_by'] == null
          ? null
          : _optionalInt(json, 'cancellation_reviewed_by'),
      cancellationReviewedAt: json['cancellation_reviewed_at'] as String?,
      createdAt: json['created_at'] as String?,
      customer: rawCustomer is Map<String, dynamic>
          ? OrderCustomerModel.fromJson(rawCustomer)
          : null,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OrderItemModel.fromJson)
          .toList(growable: false),
    );
  }
}
