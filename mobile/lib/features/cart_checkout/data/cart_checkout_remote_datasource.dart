import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

class CartCheckoutRemoteDatasource {
  const CartCheckoutRemoteDatasource(this._dio);

  final Dio _dio;

  Future<CartSummary> getCart() async {
    final res = await _dio.get<dynamic>('/cart');
    return CartModel.fromJson(_extractDataMap(res.data));
  }

  Future<CartSummary> addItem({
    required int productId,
    required int quantity,
  }) async {
    final res = await _dio.post<dynamic>(
      '/cart/items',
      data: {'product_id': productId, 'quantity': quantity},
    );
    return CartModel.fromJson(_extractDataMap(res.data));
  }

  Future<CartSummary> updateItemQuantity({
    required int cartItemId,
    required int quantity,
  }) async {
    final res = await _dio.put<dynamic>(
      '/cart/items/$cartItemId',
      data: {'quantity': quantity},
    );
    return CartModel.fromJson(_extractDataMap(res.data));
  }

  Future<CartSummary> removeItem(int cartItemId) async {
    final res = await _dio.delete<dynamic>('/cart/items/$cartItemId');
    return CartModel.fromJson(_extractDataMap(res.data));
  }

  Future<ShippingRatesResponse> calculateShippingRates(
    ShippingRatesQuery query,
  ) async {
    final body = <String, dynamic>{
      'address_id': query.addressId,
      'mode': query.mode.apiValue,
      if (query.mode == CheckoutMode.cart) 'cart_item_ids': query.cartItemIds,
      if (query.mode == CheckoutMode.buyNow) ...{
        'product_id': query.productId,
        'quantity': query.quantity,
      },
      if (query.couriers != null) 'couriers': query.couriers,
    };

    final res = await _dio.post<dynamic>(
      '/shipping/rates',
      data: body,
    );
    return ShippingRatesResponseModel.fromJson(_extractDataMap(res.data));
  }

  Future<CheckoutVoucherValidation> validateVoucher({
    required String code,
    required int subtotal,
    int shippingCost = 0,
    int protectivePackagingFee = 0,
  }) async {
    final res = await _dio.post<dynamic>(
      '/checkout/validate-voucher',
      data: <String, dynamic>{
        'code': code.trim().toUpperCase(),
        'subtotal': subtotal,
        'shipping_cost': shippingCost,
        'protective_packaging_fee': protectivePackagingFee,
      },
    );
    return CheckoutVoucherValidationModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> checkout(CheckoutSubmitInput input) async {
    final body = <String, dynamic>{
      'mode': input.mode.apiValue,
      'fulfillment_method': input.fulfillmentMethod.apiValue,
      if (input.mode == CheckoutMode.cart) 'cart_item_ids': input.cartItemIds,
      if (input.mode == CheckoutMode.buyNow) ...{
        'product_id': input.productId,
        'quantity': input.quantity,
      },
      if (input.fulfillmentMethod == FulfillmentMethod.expedition) ...{
        'address_id': input.addressId,
        'courier_code': input.courierCode,
        'courier_service': input.courierService,
      },
      if (input.handlingNotes != null &&
          input.handlingNotes!.trim().isNotEmpty)
        'handling_notes': input.handlingNotes!.trim(),
      if (input.voucherCode != null && input.voucherCode!.trim().isNotEmpty)
        'voucher_code': input.voucherCode!.trim().toUpperCase(),
    };

    final res = await _dio.post<dynamic>(
      '/checkout',
      data: body,
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Map<String, dynamic> _extractDataMap(dynamic body) {
    if (body is Map<String, dynamic> && body['data'] is Map<String, dynamic>) {
      return body['data'] as Map<String, dynamic>;
    }
    throw const ServerFailure(
      message: 'Format respons data dari server tidak sesuai.',
      code: 'INVALID_RESPONSE',
    );
  }
}
