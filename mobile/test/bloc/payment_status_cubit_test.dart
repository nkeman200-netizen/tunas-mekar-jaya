import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_cubit.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_state.dart';

import '../fixtures/payment_fixtures.dart';

class _MockPaymentRepository extends Mock implements PaymentRepository {}

void main() {
  late _MockPaymentRepository repo;

  setUp(() {
    repo = _MockPaymentRepository();
  });

  test('formatRemainingDuration displays 60:00 for 3600 seconds without % 60 bug', () {
    expect(PaymentStatusState.formatMmSs(3600), '60:00');
    expect(PaymentStatusState.formatMmSs(3599), '59:59');
    expect(PaymentStatusState.formatMmSs(5), '00:05');
    expect(PaymentStatusState.formatMmSs(0), '00:00');
  });

  blocTest<PaymentStatusCubit, PaymentStatusState>(
    'initialize(autoOpenSnap: true) fetches token once and increments snapLaunchNonce',
    build: () {
      final order = OrderModel.fromJson(PaymentFixtures.waitingOrderJson);
      when(() => repo.createOrGetSnapToken(42)).thenAnswer(
        (_) async => ApiSuccess(
          PaymentTokenResult(
            order: order,
            reused: false,
            midtransOrderId: order.orderCode,
            paymentAttempt: 1,
          ),
        ),
      );
      return PaymentStatusCubit(
        orderId: 42,
        repository: repo,
        clock: () => DateTime.utc(2026, 12, 7, 2, 0, 0),
      );
    },
    act: (cubit) async {
      await cubit.initialize(
        initialOrder: OrderModel.fromJson(PaymentFixtures.waitingOrderJson),
        autoOpenSnap: true,
      );
      // Panggilan initialize ulang tidak boleh auto-open ganda
      await cubit.initialize(
        initialOrder: OrderModel.fromJson(PaymentFixtures.waitingOrderJson),
        autoOpenSnap: true,
      );
    },
    verify: (cubit) {
      expect(cubit.state.snapLaunchNonce, 1);
      expect(cubit.state.remainingSeconds, 3600);
      expect(cubit.state.viewCategory, PaymentViewCategory.waiting);
      verify(() => repo.createOrGetSnapToken(42)).called(1);
    },
  );

  blocTest<PaymentStatusCubit, PaymentStatusState>(
    'retryChangeMethod requests new token when order payment_status is failed and updates attempt -R2',
    build: () {
      final failedOrder =
          OrderModel.fromJson(PaymentFixtures.failedRetryableOrderJson);
      final retriedOrder =
          OrderModel.fromJson(PaymentFixtures.retriedAttempt2OrderJson);

      when(() => repo.syncPaymentStatus(42)).thenAnswer(
        (_) async => ApiSuccess(
          PaymentSyncResult(order: failedOrder, gatewaySynced: true),
        ),
      );
      when(() => repo.createOrGetSnapToken(42)).thenAnswer(
        (_) async => ApiSuccess(
          PaymentTokenResult(
            order: retriedOrder,
            reused: false,
            midtransOrderId: 'TMJ-20261207-ABCD1234-R2',
            paymentAttempt: 2,
          ),
        ),
      );

      return PaymentStatusCubit(
        orderId: 42,
        repository: repo,
        clock: () => DateTime.utc(2026, 12, 7, 2, 10, 0),
      );
    },
    act: (cubit) async {
      await cubit.initialize(
        initialOrder:
            OrderModel.fromJson(PaymentFixtures.failedRetryableOrderJson),
        autoOpenSnap: false,
      );
      expect(cubit.state.viewCategory, PaymentViewCategory.failedOrExpired);
      await cubit.openPayment();
    },
    verify: (cubit) {
      expect(cubit.state.order?.paymentAttempt, 2);
      expect(cubit.state.order?.paymentStatus, 'unpaid');
      expect(cubit.state.snapLaunchNonce, 1);
      expect(cubit.state.viewCategory, PaymentViewCategory.waiting);
    },
  );

  blocTest<PaymentStatusCubit, PaymentStatusState>(
    'openPayment receiving 409 Conflict automatically refreshes getOrderDetail to transition UI without leftover error banner',
    build: () {
      final paidOrder = OrderModel.fromJson(PaymentFixtures.paidOrderJson);
      when(() => repo.createOrGetSnapToken(42)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            code: 'ORDER_NOT_PAYABLE',
            message: 'Pesanan sudah lunas.',
            statusCode: 409,
          ),
        ),
      );
      when(() => repo.getOrderDetail(42)).thenAnswer(
        (_) async => ApiSuccess(paidOrder),
      );

      return PaymentStatusCubit(
        orderId: 42,
        repository: repo,
        clock: () => DateTime.utc(2026, 12, 7, 2, 59, 0),
      );
    },
    act: (cubit) async {
      await cubit.initialize(
        initialOrder: OrderModel.fromJson(PaymentFixtures.waitingOrderJson),
        autoOpenSnap: false,
      );
      await cubit.openPayment();
    },
    verify: (cubit) {
      expect(cubit.state.viewCategory, PaymentViewCategory.success);
      expect(cubit.state.order?.status, 'processing');
      expect(cubit.state.order?.paymentStatus, 'paid');
      expect(cubit.state.bannerMessage, isNull);
      verify(() => repo.getOrderDetail(42)).called(1);
    },
  );

  test('bounded backoff stops after max 2 attempts when server clock lags and close cancels timers', () async {
    final waiting = OrderModel.fromJson(PaymentFixtures.waitingOrderJson);
    when(() => repo.getOrderDetail(42)).thenAnswer(
      (_) async => ApiSuccess(waiting),
    );

    final cubit = PaymentStatusCubit(
      orderId: 42,
      repository: repo,
      clock: () => DateTime.utc(2026, 12, 7, 3, 0, 1), // melewati expires_at
      expiryBackoffDelay: const Duration(milliseconds: 25),
    );

    await cubit.initialize(initialOrder: waiting, autoOpenSnap: false);
    // Tunggu attempt 0 (Duration.zero) dan attempt 1 (25ms)
    await Future<void>.delayed(const Duration(milliseconds: 120));

    verify(() => repo.getOrderDetail(42)).called(2);
    expect(cubit.state.expirySyncExhausted, isTrue);
    expect(cubit.state.bannerMessage, isNotNull);

    // Pastikan close membatalkan seluruh timer aktif tanpa error
    await cubit.close();
    expect(cubit.isClosed, isTrue);
  });
}
