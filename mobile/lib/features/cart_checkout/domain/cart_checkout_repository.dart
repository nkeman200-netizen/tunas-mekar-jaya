import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

abstract interface class CartCheckoutRepository {
  Future<ApiResult<CartSummary>> getCart();

  Future<ApiResult<CartSummary>> addItem({
    required int productId,
    required int quantity,
  });

  Future<ApiResult<CartSummary>> updateItemQuantity({
    required int cartItemId,
    required int quantity,
  });

  Future<ApiResult<CartSummary>> removeItem(int cartItemId);

  Future<ApiResult<ShippingRatesResponse>> calculateShippingRates(
    ShippingRatesQuery query,
  );

  Future<ApiResult<CheckoutVoucherValidation>> validateVoucher({
    required String code,
    required int subtotal,
    int shippingCost = 0,
    int protectivePackagingFee = 0,
  });

  Future<ApiResult<OrderSummary>> checkout(CheckoutSubmitInput input);
}
