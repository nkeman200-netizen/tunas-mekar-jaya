import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

enum CheckoutMode {
  cart('cart'),
  buyNow('buy_now');

  const CheckoutMode(this.apiValue);
  final String apiValue;
}

enum FulfillmentMethod {
  expedition('expedition'),
  pickup('pickup');

  const FulfillmentMethod(this.apiValue);
  final String apiValue;
}

class CartItem extends Equatable {
  const CartItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productSlug,
    required this.unitPrice,
    required this.stock,
    required this.weightGrams,
    required this.butuhKemasanProtektif,
    required this.quantity,
    required this.lineSubtotal,
    required this.isAvailable,
    this.productImageUrl,
  });

  final int id;
  final int productId;
  final String productName;
  final String productSlug;
  final String? productImageUrl;
  final int unitPrice;
  final int stock;
  final int weightGrams;
  final bool butuhKemasanProtektif;
  final int quantity;
  final int lineSubtotal;
  final bool isAvailable;

  @override
  List<Object?> get props => [
        id,
        productId,
        productName,
        productSlug,
        productImageUrl,
        unitPrice,
        stock,
        weightGrams,
        butuhKemasanProtektif,
        quantity,
        lineSubtotal,
        isAvailable,
      ];
}

class CartSummary extends Equatable {
  const CartSummary({
    required this.items,
    required this.totalItems,
    required this.totalQuantity,
    required this.subtotal,
  });

  static const empty = CartSummary(
    items: [],
    totalItems: 0,
    totalQuantity: 0,
    subtotal: 0,
  );

  final List<CartItem> items;
  final int totalItems;
  final int totalQuantity;
  final int subtotal;

  @override
  List<Object?> get props => [items, totalItems, totalQuantity, subtotal];
}

class ShippingRateOption extends Equatable {
  const ShippingRateOption({
    required this.courierCode,
    required this.courierName,
    required this.service,
    required this.description,
    required this.cost,
    required this.etd,
  });

  final String courierCode;
  final String courierName;
  final String service;
  final String description;
  final int cost;
  final String etd;

  @override
  List<Object?> get props => [
        courierCode,
        courierName,
        service,
        description,
        cost,
        etd,
      ];
}

class ShippingRatesResponse extends Equatable {
  const ShippingRatesResponse({
    required this.originSubdistrictId,
    required this.destinationSubdistrictId,
    required this.totalWeightGrams,
    required this.protectivePackagingUnitCount,
    required this.protectivePackagingFee,
    required this.rates,
  });

  final int originSubdistrictId;
  final int destinationSubdistrictId;
  final int totalWeightGrams;
  final int protectivePackagingUnitCount;
  final int protectivePackagingFee;
  final List<ShippingRateOption> rates;

  @override
  List<Object?> get props => [
        originSubdistrictId,
        destinationSubdistrictId,
        totalWeightGrams,
        protectivePackagingUnitCount,
        protectivePackagingFee,
        rates,
      ];
}

class ShippingRatesQuery extends Equatable {
  const ShippingRatesQuery({
    required this.addressId,
    required this.mode,
    this.cartItemIds,
    this.productId,
    this.quantity,
    this.couriers,
  });

  final int addressId;
  final CheckoutMode mode;
  final List<int>? cartItemIds;
  final int? productId;
  final int? quantity;
  final List<String>? couriers;

  @override
  List<Object?> get props => [
        addressId,
        mode,
        cartItemIds,
        productId,
        quantity,
        couriers,
      ];
}

class CheckoutSubmitInput extends Equatable {
  const CheckoutSubmitInput({
    required this.mode,
    required this.fulfillmentMethod,
    this.cartItemIds,
    this.productId,
    this.quantity,
    this.addressId,
    this.courierCode,
    this.courierService,
    this.handlingNotes,
    this.voucherCode,
  });

  final CheckoutMode mode;
  final FulfillmentMethod fulfillmentMethod;
  final List<int>? cartItemIds;
  final int? productId;
  final int? quantity;
  final int? addressId;
  final String? courierCode;
  final String? courierService;
  final String? handlingNotes;
  final String? voucherCode;

  @override
  List<Object?> get props => [
        mode,
        fulfillmentMethod,
        cartItemIds,
        productId,
        quantity,
        addressId,
        courierCode,
        courierService,
        handlingNotes,
        voucherCode,
      ];
}

class OrderShippingAddress extends Equatable {
  const OrderShippingAddress({
    required this.recipientName,
    required this.recipientPhone,
    required this.fullAddress,
    this.provinceId,
    this.provinceName,
    this.cityId,
    this.cityName,
    this.subdistrictId,
    this.subdistrictName,
    this.postalCode,
  });

  final String recipientName;
  final String recipientPhone;
  final int? provinceId;
  final String? provinceName;
  final int? cityId;
  final String? cityName;
  final int? subdistrictId;
  final String? subdistrictName;
  final String? postalCode;
  final String fullAddress;

  String get regionLine => [
        if (subdistrictName != null && subdistrictName!.isNotEmpty)
          subdistrictName!,
        if (cityName != null && cityName!.isNotEmpty) cityName!,
        if (provinceName != null && provinceName!.isNotEmpty) provinceName!,
      ].join(', ');

  @override
  List<Object?> get props => [
        recipientName,
        recipientPhone,
        provinceId,
        provinceName,
        cityId,
        cityName,
        subdistrictId,
        subdistrictName,
        postalCode,
        fullAddress,
      ];
}

class OrderItemSummary extends Equatable {
  const OrderItemSummary({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productSlug,
    required this.unitPrice,
    required this.weightGrams,
    required this.butuhKemasanProtektif,
    required this.packagingFeePerUnit,
    required this.quantity,
    required this.lineSubtotal,
    required this.linePackagingFee,
    this.productImageUrl,
    this.review,
  });

  final int id;
  final int productId;
  final String productName;
  final String productSlug;
  final String? productImageUrl;
  final int unitPrice;
  final int weightGrams;
  final bool butuhKemasanProtektif;
  final int packagingFeePerUnit;
  final int quantity;
  final int lineSubtotal;
  final int linePackagingFee;
  final OrderItemReview? review;

  @override
  List<Object?> get props => [
        id,
        productId,
        productName,
        productSlug,
        productImageUrl,
        unitPrice,
        weightGrams,
        butuhKemasanProtektif,
        packagingFeePerUnit,
        quantity,
        lineSubtotal,
        linePackagingFee,
        review,
      ];
}

class OrderCustomerSummary extends Equatable {
  const OrderCustomerSummary({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;

  @override
  List<Object?> get props => [id, name, email, phone];
}

class OrderSummary extends Equatable {
  const OrderSummary({
    required this.id,
    required this.orderCode,
    required this.userId,
    required this.fulfillmentMethod,
    required this.status,
    required this.paymentStatus,
    required this.subtotal,
    required this.shippingCost,
    required this.protectivePackagingFee,
    required this.discountAmount,
    required this.totalAmount,
    required this.totalWeightGrams,
    required this.items,
    this.midtransOrderId,
    this.paymentAttempt = 0,
    this.refundStatus,
    this.voucherCode,
    this.courierCode,
    this.courierName,
    this.courierService,
    this.courierEtd,
    this.trackingNumber,
    this.shippingAddress,
    this.handlingNotes,
    this.snapToken,
    this.snapRedirectUrl,
    this.paymentType,
    this.expiresAt,
    this.paidAt,
    this.shippedAt,
    this.completedAt,
    this.cancelledAt,
    this.cancellationReason,
    this.cancellationRequestedAt,
    this.cancellationReviewedBy,
    this.cancellationReviewedAt,
    this.createdAt,
    this.customer,
  });

  final int id;
  final String orderCode;
  final String? midtransOrderId;
  final int paymentAttempt;
  final int userId;
  final String fulfillmentMethod;
  final String status;
  final String paymentStatus;
  final String? refundStatus;
  final int subtotal;
  final int shippingCost;
  final int protectivePackagingFee;
  final int discountAmount;
  final String? voucherCode;
  final int totalAmount;
  final int totalWeightGrams;
  final String? courierCode;
  final String? courierName;
  final String? courierService;
  final String? courierEtd;
  final String? trackingNumber;
  final OrderShippingAddress? shippingAddress;
  final String? handlingNotes;
  final String? snapToken;
  final String? snapRedirectUrl;
  final String? paymentType;
  final String? expiresAt;
  final String? paidAt;
  final String? shippedAt;
  final String? completedAt;
  final String? cancelledAt;
  final String? cancellationReason;
  final String? cancellationRequestedAt;
  final int? cancellationReviewedBy;
  final String? cancellationReviewedAt;
  final String? createdAt;
  final OrderCustomerSummary? customer;
  final List<OrderItemSummary> items;

  @override
  List<Object?> get props => [
        id,
        orderCode,
        midtransOrderId,
        paymentAttempt,
        userId,
        fulfillmentMethod,
        status,
        paymentStatus,
        refundStatus,
        subtotal,
        shippingCost,
        protectivePackagingFee,
        discountAmount,
        voucherCode,
        totalAmount,
        totalWeightGrams,
        courierCode,
        courierName,
        courierService,
        courierEtd,
        trackingNumber,
        shippingAddress,
        handlingNotes,
        snapToken,
        snapRedirectUrl,
        paymentType,
        expiresAt,
        paidAt,
        shippedAt,
        completedAt,
        cancelledAt,
        cancellationReason,
        cancellationRequestedAt,
        cancellationReviewedBy,
        cancellationReviewedAt,
        createdAt,
        customer,
        items,
      ];
}

class CheckoutLineItem extends Equatable {
  const CheckoutLineItem({
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.weightGrams,
    required this.butuhKemasanProtektif,
    required this.quantity,
    this.cartItemId,
    this.productImageUrl,
  });

  final int? cartItemId;
  final int productId;
  final String productName;
  final String? productImageUrl;
  final int unitPrice;
  final int weightGrams;
  final bool butuhKemasanProtektif;
  final int quantity;

  int get lineSubtotal => unitPrice * quantity;

  @override
  List<Object?> get props => [
        cartItemId,
        productId,
        productName,
        productImageUrl,
        unitPrice,
        weightGrams,
        butuhKemasanProtektif,
        quantity,
      ];
}

class CheckoutArgs extends Equatable {
  const CheckoutArgs._({
    required this.mode,
    required this.items,
  });

  factory CheckoutArgs.cart({required List<CartItem> items}) {
    return CheckoutArgs._(
      mode: CheckoutMode.cart,
      items: items
          .map(
            (e) => CheckoutLineItem(
              cartItemId: e.id,
              productId: e.productId,
              productName: e.productName,
              productImageUrl: e.productImageUrl,
              unitPrice: e.unitPrice,
              weightGrams: e.weightGrams,
              butuhKemasanProtektif: e.butuhKemasanProtektif,
              quantity: e.quantity,
            ),
          )
          .toList(growable: false),
    );
  }

  factory CheckoutArgs.buyNow({
    required StorefrontProduct product,
    int quantity = 1,
  }) {
    return CheckoutArgs._(
      mode: CheckoutMode.buyNow,
      items: [
        CheckoutLineItem(
          productId: product.id,
          productName: product.name,
          productImageUrl: product.primaryImageUrl,
          unitPrice: product.price,
          weightGrams: product.weightGrams,
          butuhKemasanProtektif: product.butuhKemasanProtektif,
          quantity: quantity,
        ),
      ],
    );
  }

  final CheckoutMode mode;
  final List<CheckoutLineItem> items;

  int get subtotal => items.fold(0, (sum, item) => sum + item.lineSubtotal);

  int get totalWeightGrams =>
      items.fold(0, (sum, item) => sum + (item.weightGrams * item.quantity));

  int get protectiveUnitCount => items.fold(
        0,
        (sum, item) =>
            sum + (item.butuhKemasanProtektif ? item.quantity : 0),
      );

  List<int> get cartItemIds =>
      items.map((e) => e.cartItemId).whereType<int>().toList(growable: false);

  @override
  List<Object?> get props => [mode, items];
}
