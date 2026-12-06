import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/help/data/platform_url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/payment/data/payment_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/payment/data/payment_repository_impl.dart';

import '../fixtures/payment_fixtures.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio dio;
  late PaymentRemoteDatasource datasource;
  late PaymentRepositoryImpl repository;

  setUp(() {
    dio = _MockDio();
    datasource = PaymentRemoteDatasource(dio);
    repository = PaymentRepositoryImpl(datasource);
  });

  test('OrderModel parses midtransOrderId, paymentAttempt, paidAt, cancelledAt, and cancellationReason', () {
    final paid = OrderModel.fromJson(PaymentFixtures.paidOrderJson);
    expect(paid.midtransOrderId, 'TMJ-20261207-ABCD1234');
    expect(paid.paymentAttempt, 1);
    expect(paid.paidAt, '2026-12-07T02:05:00Z');
    expect(paid.cancelledAt, isNull);

    final expired = OrderModel.fromJson(PaymentFixtures.expiredOrderJson);
    expect(expired.cancelledAt, '2026-12-07T03:00:05Z');
    expect(
      expired.cancellationReason,
      'Melewati batas waktu pembayaran 1 jam.',
    );
  });

  test('PaymentRepositoryImpl calls relative endpoints without /api/v1 prefix', () async {
    when(() => dio.get<dynamic>('/orders/42')).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/orders/42'),
        statusCode: 200,
        data: {
          'status': 'success',
          'message': 'OK',
          'data': PaymentFixtures.waitingOrderJson,
        },
      ),
    );
    when(() => dio.post<dynamic>('/orders/42/payment-token')).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/orders/42/payment-token'),
        statusCode: 200,
        data: {
          'status': 'success',
          'message': 'OK',
          'data': PaymentFixtures.retriedAttempt2OrderJson,
          'meta': {
            'reused': false,
            'midtrans_order_id': 'TMJ-20261207-ABCD1234-R2',
            'payment_attempt': 2,
          },
        },
      ),
    );
    when(() => dio.post<dynamic>('/orders/42/payment-status/sync')).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/orders/42/payment-status/sync'),
        statusCode: 200,
        data: {
          'status': 'success',
          'message': 'OK',
          'data': PaymentFixtures.paidOrderJson,
          'meta': {
            'gateway_synced': true,
          },
        },
      ),
    );

    final detailRes = await repository.getOrderDetail(42);
    expect(detailRes, isA<ApiSuccess<dynamic>>());

    final tokenRes = await repository.createOrGetSnapToken(42);
    expect(tokenRes, isA<ApiSuccess<dynamic>>());
    final tokenSuccess = (tokenRes as ApiSuccess).data;
    expect(tokenSuccess.reused, isFalse);
    expect(tokenSuccess.midtransOrderId, 'TMJ-20261207-ABCD1234-R2');
    expect(tokenSuccess.paymentAttempt, 2);

    final syncRes = await repository.syncPaymentStatus(42);
    expect(syncRes, isA<ApiSuccess<dynamic>>());
    final syncSuccess = (syncRes as ApiSuccess).data;
    expect(syncSuccess.gatewaySynced, isTrue);
    expect(syncSuccess.order.paymentStatus, 'paid');
  });

  test('sanitizeCustomerRedirect allows positive /orders/:id/payment and rejects invalid ids', () {
    expect(sanitizeCustomerRedirect('/orders/42/payment'), '/orders/42/payment');
    expect(sanitizeCustomerRedirect('/orders/0/payment'), '/home');
    expect(sanitizeCustomerRedirect('/orders/abc/payment'), '/home');
    expect(sanitizeCustomerRedirect('/orders/42/payment?foo=1'), '/home');
  });

  test('PlatformUrlLauncherService allows e-wallet deep links separately from WhatsApp links', () {
    expect(
      PlatformUrlLauncherService.isAllowedPaymentDeepLinkUri(
        Uri.parse('gojek://gopay/merchanttransfer?id=123'),
      ),
      isTrue,
    );
    expect(
      PlatformUrlLauncherService.isAllowedPaymentDeepLinkUri(
        Uri.parse('dana://pay?id=1'),
      ),
      isTrue,
    );
    expect(
      PlatformUrlLauncherService.isAllowedPaymentDeepLinkUri(
        Uri.parse('https://evil.example.com'),
      ),
      isFalse,
    );
    expect(
      PlatformUrlLauncherService.isAllowedWhatsappUri(
        Uri.parse('gojek://gopay/merchanttransfer?id=123'),
      ),
      isFalse,
    );
  });
}
