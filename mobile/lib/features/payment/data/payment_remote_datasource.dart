import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';

class PaymentRemoteDatasource {
  const PaymentRemoteDatasource(this._dio);

  final Dio _dio;

  Future<OrderSummary> getOrderDetail(int orderId) async {
    final res = await _dio.get<dynamic>('/orders/$orderId');
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<PaymentTokenResult> createOrGetSnapToken(int orderId) async {
    final res = await _dio.post<dynamic>('/orders/$orderId/payment-token');
    final root = _extractRootMap(res.data);
    final order = OrderModel.fromJson(_extractDataMap(root));
    final meta = _extractMetaMap(root);

    return PaymentTokenResult(
      order: order,
      reused: meta['reused'] as bool? ?? false,
      midtransOrderId:
          (meta['midtrans_order_id'] as String?) ??
          order.midtransOrderId ??
          order.orderCode,
      paymentAttempt:
          (meta['payment_attempt'] as num?)?.toInt() ?? order.paymentAttempt,
    );
  }

  Future<PaymentSyncResult> syncPaymentStatus(int orderId) async {
    final res = await _dio.post<dynamic>('/orders/$orderId/payment-status/sync');
    final root = _extractRootMap(res.data);
    final order = OrderModel.fromJson(_extractDataMap(root));
    final meta = _extractMetaMap(root);

    return PaymentSyncResult(
      order: order,
      gatewaySynced: meta['gateway_synced'] as bool? ?? false,
    );
  }

  Map<String, dynamic> _extractRootMap(dynamic payload) {
    if (payload is! Map<String, dynamic>) {
      throw const ServerFailure(
        code: 'INVALID_RESPONSE',
        message: 'Format respons server pembayaran tidak valid.',
      );
    }
    return payload;
  }

  Map<String, dynamic> _extractDataMap(dynamic payload) {
    final root = _extractRootMap(payload);
    final data = root['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerFailure(
        code: 'INVALID_RESPONSE',
        message: 'Data pesanan tidak valid.',
      );
    }
    return data;
  }

  Map<String, dynamic> _extractMetaMap(Map<String, dynamic> root) {
    final meta = root['meta'];
    if (meta is Map<String, dynamic>) {
      return meta;
    }
    return const {};
  }
}
