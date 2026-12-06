import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/data/payment_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  const PaymentRepositoryImpl(this._remote);

  final PaymentRemoteDatasource _remote;

  @override
  Future<ApiResult<OrderSummary>> getOrderDetail(int orderId) =>
      guardApiCall(() => _remote.getOrderDetail(orderId));

  @override
  Future<ApiResult<PaymentTokenResult>> createOrGetSnapToken(int orderId) =>
      guardApiCall(() => _remote.createOrGetSnapToken(orderId));

  @override
  Future<ApiResult<PaymentSyncResult>> syncPaymentStatus(int orderId) =>
      guardApiCall(() => _remote.syncPaymentStatus(orderId));
}
