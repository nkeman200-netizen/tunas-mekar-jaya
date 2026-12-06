import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';

abstract interface class PaymentRepository {
  Future<ApiResult<OrderSummary>> getOrderDetail(int orderId);

  Future<ApiResult<PaymentTokenResult>> createOrGetSnapToken(int orderId);

  Future<ApiResult<PaymentSyncResult>> syncPaymentStatus(int orderId);
}
