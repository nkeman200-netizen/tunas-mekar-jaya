import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

class CartCheckoutRepositoryImpl implements CartCheckoutRepository {
  const CartCheckoutRepositoryImpl(this._datasource);

  final CartCheckoutRemoteDatasource _datasource;

  @override
  Future<ApiResult<CartSummary>> getCart() => guardApiCall(_datasource.getCart);

  @override
  Future<ApiResult<CartSummary>> addItem({
    required int productId,
    required int quantity,
  }) =>
      guardApiCall(
        () => _datasource.addItem(productId: productId, quantity: quantity),
      );

  @override
  Future<ApiResult<CartSummary>> updateItemQuantity({
    required int cartItemId,
    required int quantity,
  }) =>
      guardApiCall(
        () => _datasource.updateItemQuantity(
          cartItemId: cartItemId,
          quantity: quantity,
        ),
      );

  @override
  Future<ApiResult<CartSummary>> removeItem(int cartItemId) =>
      guardApiCall(() => _datasource.removeItem(cartItemId));

  @override
  Future<ApiResult<ShippingRatesResponse>> calculateShippingRates(
    ShippingRatesQuery query,
  ) =>
      guardApiCall(() => _datasource.calculateShippingRates(query));

  @override
  Future<ApiResult<CheckoutVoucherValidation>> validateVoucher({
    required String code,
    required int subtotal,
    int shippingCost = 0,
    int protectivePackagingFee = 0,
  }) =>
      guardApiCall(
        () => _datasource.validateVoucher(
          code: code,
          subtotal: subtotal,
          shippingCost: shippingCost,
          protectivePackagingFee: protectivePackagingFee,
        ),
      );

  @override
  Future<ApiResult<OrderSummary>> checkout(CheckoutSubmitInput input) =>
      guardApiCall(() => _datasource.checkout(input));
}
