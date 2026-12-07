import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_state.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_state.dart';

import '../../fixtures/orders_fixtures.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

void main() {
  late _MockOrdersRepository repo;
  late _MockCartCheckoutRepository cartRepo;

  setUpAll(() {
    registerFallbackValue(CustomerOrderTab.all);
    registerFallbackValue(AdminOrderTab.all);
  });

  setUp(() {
    repo = _MockOrdersRepository();
    cartRepo = _MockCartCheckoutRepository();
  });

  group('CartCubit.replaceCartSummary', () {
    test('memperbarui cart, status loaded, dan memilih productId yang baru ditambahkan', () {
      final cubit = CartCubit(cartRepo);
      final buyAgain =
          BuyAgainResultModel.fromJson(OrdersFixtures.buyAgainPartialResultJson);

      cubit.replaceCartSummary(
        buyAgain.cart,
        selectProductIds: buyAgain.addedItems.map((e) => e.productId),
      );

      expect(cubit.state.status, CartStatus.loaded);
      expect(cubit.state.cart.totalQuantity, 2);
      expect(cubit.state.selectedIds, {91});
      cubit.close();
    });
  });

  group('CustomerOrdersCubit', () {
    test('race guard selectTab mengabaikan respons lama & mereset isLoadingMore', () async {
      final cubit = CustomerOrdersCubit(repo);
      final slowUnpaidCompleter = Completer<ApiResult<PaginatedOrdersResult>>();

      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.unpaid,
          page: 1,
          perPage: any(named: 'perPage'),
          query: any(named: 'query'),
        ),
      ).thenAnswer((_) => slowUnpaidCompleter.future);

      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.completed,
          page: 1,
          perPage: any(named: 'perPage'),
          query: any(named: 'query'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.completedOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      final firstFuture = cubit.selectTab(CustomerOrderTab.unpaid);
      await cubit.selectTab(CustomerOrderTab.completed);

      slowUnpaidCompleter.complete(
        ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.unpaidOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      await firstFuture;

      expect(cubit.state.activeTab, CustomerOrderTab.completed);
      expect(cubit.state.orders.single.status, 'completed');
      expect(cubit.state.isLoadingMore, isFalse);
      await cubit.close();
    });

    test('loadMore menduplikasi ID dengan aman & confirmReceived memperbarui order', () async {
      final cubit = CustomerOrdersCubit(repo);
      final orderShipped =
          OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson);
      final orderCompleted =
          OrderModel.fromJson(OrdersFixtures.completedOrderJson);

      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.all,
          page: 1,
          perPage: any(named: 'perPage'),
          query: any(named: 'query'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [orderShipped],
            page: 1,
            perPage: 1,
            total: 2,
            totalPages: 2,
          ),
        ),
      );

      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.all,
          page: 2,
          perPage: any(named: 'perPage'),
          query: any(named: 'query'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            // Simulasi duplikat id 44 + item baru id 45 akibat pergeseran lazy expiry
            items: [orderShipped, orderCompleted],
            page: 2,
            perPage: 1,
            total: 2,
            totalPages: 2,
          ),
        ),
      );

      await cubit.loadOrders();
      await cubit.loadMore();

      expect(cubit.state.orders.map((e) => e.id).toList(), [44, 45]);
      expect(cubit.state.hasMore, isFalse);

      when(() => repo.confirmReceived(44)).thenAnswer(
        (_) async => ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.shippedExpeditionOrderJson,
            'status': 'completed',
            'completed_at': '2026-12-07T08:00:00Z',
          }),
        ),
      );

      final ok = await cubit.confirmReceived(44);
      expect(ok, isTrue);
      expect(
        cubit.state.orders.firstWhere((e) => e.id == 44).status,
        'completed',
      );
      await cubit.close();
    });
  });

  group('AdminOrdersCubit & AdminOrderDetailCubit', () {
    test('loadOrders admin & auto-reload ketika 409 ORDER_CANCELLATION_PENDING', () async {
      final listCubit = AdminOrdersCubit(repo);
      when(
        () => repo.fetchAdminOrders(
          tab: AdminOrderTab.cancelRequested,
          page: 1,
          perPage: any(named: 'perPage'),
          query: any(named: 'query'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      await listCubit.selectTab(AdminOrderTab.cancelRequested);
      expect(listCubit.state.status, AdminOrdersStatus.populated);
      expect(listCubit.state.orders.single.customer?.name, 'Rina Sari');
      await listCubit.close();

      final detailCubit = AdminOrderDetailCubit(orderId: 47, repository: repo);
      var detailFetchCount = 0;
      when(() => repo.fetchAdminOrderDetail(47)).thenAnswer((_) async {
        detailFetchCount++;
        if (detailFetchCount == 1) {
          return ApiSuccess(
            OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
          );
        }
        return ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.cancelRequestedAdminOrderJson,
            'id': 47,
          }),
        );
      });

      await detailCubit.loadDetail();
      expect(detailCubit.state.order?.status, 'processing');

      when(
        () => repo.updateAdminOrderStatus(
          orderId: 47,
          status: 'shipped',
          trackingNumber: 'JP-99887766',
        ),
      ).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            code: 'ORDER_CANCELLATION_PENDING',
            message: 'Pesanan sedang menunggu keputusan pembatalan dari Owner.',
            statusCode: 409,
          ),
        ),
      );

      final ok = await detailCubit.updateStatus(
        status: 'shipped',
        trackingNumber: 'JP-99887766',
      );
      expect(ok, isFalse);
      expect(detailCubit.state.status, AdminOrderDetailStatus.populated);
      expect(detailCubit.state.order?.status, 'cancel_requested');
      expect(
        detailCubit.state.actionError,
        contains('menunggu keputusan pembatalan'),
      );
      await detailCubit.close();
    });

    test('AdminOrdersCubit resetFilters 1-request & loadMore gagal memancarkan actionError', () async {
      final cubit = AdminOrdersCubit(repo, perPage: 1);
      when(
        () => repo.fetchAdminOrders(
          tab: AdminOrderTab.processing,
          page: 1,
          perPage: 1,
          query: any(named: 'query'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson)],
            page: 1,
            perPage: 1,
            total: 2,
            totalPages: 2,
          ),
        ),
      );
      when(
        () => repo.fetchAdminOrders(
          tab: AdminOrderTab.processing,
          page: 2,
          perPage: 1,
          query: 'Rina',
        ),
      ).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(code: 'SERVER_ERROR', message: 'Gagal muat halaman 2'),
        ),
      );
      when(
        () => repo.fetchAdminOrders(
          tab: AdminOrderTab.all,
          page: 1,
          perPage: 1,
          query: '',
        ),
      ).thenAnswer(
        (_) async => const ApiSuccess(
          PaginatedOrdersResult(
            items: [],
            page: 1,
            perPage: 1,
            total: 0,
            totalPages: 0,
          ),
        ),
      );

      await cubit.selectTab(AdminOrderTab.processing);
      await cubit.search('Rina');
      await cubit.loadMore();
      expect(cubit.state.actionError, 'Gagal muat halaman 2');
      cubit.clearFeedback();
      expect(cubit.state.actionError, isNull);

      await cubit.resetFilters();
      expect(cubit.state.activeTab, AdminOrderTab.all);
      expect(cubit.state.searchQuery, '');
      verify(
        () => repo.fetchAdminOrders(
          tab: AdminOrderTab.all,
          page: 1,
          perPage: 1,
          query: '',
        ),
      ).called(1);
      await cubit.close();
    });
  });

  group('CustomerOrderDetailCubit & tab inDelivery auto-refetch', () {
    test('loadDetail error, confirmReceived, buyAgain sukses & 409 BUY_AGAIN_UNAVAILABLE', () async {
      final detailCubit = CustomerOrderDetailCubit(orderId: 44, repository: repo);
      when(() => repo.fetchCustomerOrderDetail(44)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(code: 'ORDER_NOT_FOUND', message: 'Pesanan tidak ditemukan.', statusCode: 404),
        ),
      );
      await detailCubit.loadDetail();
      expect(detailCubit.state.status, CustomerOrderDetailStatus.error);

      when(() => repo.fetchCustomerOrderDetail(44)).thenAnswer(
        (_) async => ApiSuccess(OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson)),
      );
      await detailCubit.loadDetail();
      expect(detailCubit.state.status, CustomerOrderDetailStatus.populated);

      when(() => repo.confirmReceived(44)).thenAnswer(
        (_) async => ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.completedOrderJson,
            'id': 44,
          }),
        ),
      );
      expect(await detailCubit.confirmReceived(), isTrue);
      expect(detailCubit.state.order?.status, 'completed');

      when(() => repo.buyAgain(44)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            code: 'BUY_AGAIN_UNAVAILABLE',
            message: 'Tidak ada produk yang tersedia untuk dibeli lagi.',
            statusCode: 409,
          ),
        ),
      );
      expect(await detailCubit.buyAgain(), isNull);
      expect(detailCubit.state.actionError, contains('Tidak ada produk'));

      when(() => repo.buyAgain(44)).thenAnswer(
        (_) async => ApiSuccess(
          BuyAgainResultModel.fromJson(OrdersFixtures.buyAgainPartialResultJson),
        ),
      );
      final buyRes = await detailCubit.buyAgain();
      expect(buyRes?.addedItems, hasLength(1));
      await detailCubit.close();
    });

    test('confirmReceived di tab inDelivery saat halaman 1 kosong & hasMore=true otomatis memuat ulang', () async {
      final cubit = CustomerOrdersCubit(repo, perPage: 1);
      var callIdx = 0;
      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.inDelivery,
          page: 1,
          perPage: 1,
          query: '',
        ),
      ).thenAnswer((_) async {
        callIdx++;
        if (callIdx == 1) {
          return ApiSuccess(
            PaginatedOrdersResult(
              items: [OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson)],
              page: 1,
              perPage: 1,
              total: 2,
              totalPages: 2,
            ),
          );
        }
        return ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson({...OrdersFixtures.shippedExpeditionOrderJson, 'id': 49})],
            page: 1,
            perPage: 1,
            total: 1,
            totalPages: 1,
          ),
        );
      });
      when(() => repo.confirmReceived(44)).thenAnswer(
        (_) async => ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.completedOrderJson,
            'id': 44,
          }),
        ),
      );

      await cubit.selectTab(CustomerOrderTab.inDelivery);
      await cubit.confirmReceived(44);
      expect(cubit.state.status, CustomerOrdersStatus.populated);
      expect(cubit.state.orders.single.id, 49);
      await cubit.close();
    });

    test('CustomerOrderDetailCubit.cancelOrder me-refresh detail saat 409 ORDER_PAYMENT_EXPIRED', () async {
      var loadCount = 0;
      when(() => repo.fetchCustomerOrderDetail(42)).thenAnswer((_) async {
        loadCount++;
        if (loadCount == 1) {
          return ApiSuccess(OrderModel.fromJson(OrdersFixtures.unpaidOrderJson));
        }
        return ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.instantCancelledUnpaidOrderJson,
            'payment_status': 'expired',
            'cancellation_reason': 'Melewati batas waktu pembayaran 1 jam.',
          }),
        );
      });
      when(
        () => repo.cancelCustomerOrder(orderId: 42, reason: null),
      ).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            code: 'ORDER_PAYMENT_EXPIRED',
            message: 'Batas waktu pembayaran telah berakhir.',
            statusCode: 409,
          ),
        ),
      );

      final detailCubit = CustomerOrderDetailCubit(orderId: 42, repository: repo);
      await detailCubit.loadDetail();
      final ok = await detailCubit.cancelOrder();
      expect(ok, isFalse);
      expect(detailCubit.state.order?.paymentStatus, 'expired');
      expect(detailCubit.state.actionError, contains('Batas waktu pembayaran'));
      await detailCubit.close();
    });

    test('OwnerCancellationsCubit memfilter tab, approve, reject, dan markRefundCompleted', () async {
      when(
        () => repo.fetchOwnerCancellations(
          tab: OwnerCancellationTab.pending,
          page: 1,
          perPage: 20,
          query: '',
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.approveCancellation(46)).thenAnswer(
        (_) async => ApiSuccess(
          OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson),
        ),
      );

      final ownerCubit = OwnerCancellationsCubit(repo);
      await ownerCubit.loadCancellations();
      expect(ownerCubit.state.orders, hasLength(1));

      final approved = await ownerCubit.approveCancellation(46);
      expect(approved, isTrue);
      // Di tab pending, order yang sudah di-approve otomatis dikeluarkan sehingga jadi empty
      expect(ownerCubit.state.orders, isEmpty);
      expect(ownerCubit.state.status, OwnerCancellationsStatus.empty);

      when(
        () => repo.fetchOwnerCancellations(
          tab: OwnerCancellationTab.approvedRefundPending,
          page: 1,
          perPage: 20,
          query: '',
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.markRefundCompleted(46)).thenAnswer(
        (_) async => ApiSuccess(
          OrderModel.fromJson({
            ...OrdersFixtures.refundCompletedOrderJson,
            'id': 46,
          }),
        ),
      );

      await ownerCubit.selectTab(OwnerCancellationTab.approvedRefundPending);
      expect(ownerCubit.state.orders, hasLength(1));

      final refunded = await ownerCubit.markRefundCompleted(46);
      expect(refunded, isTrue);
      expect(ownerCubit.state.orders, isEmpty);
      await ownerCubit.close();
    });

    test('CustomerOrdersCubit.cancelOrder menangani batal instan, 409 ORDER_PAYMENT_EXPIRED, & OwnerCancellationsCubit reject/error/race-guard', () async {
      final custCubit = CustomerOrdersCubit(repo);
      var custFetchCount = 0;
      when(
        () => repo.fetchCustomerOrders(
          tab: CustomerOrderTab.unpaid,
          page: 1,
          perPage: 20,
          query: '',
        ),
      ).thenAnswer((_) async {
        custFetchCount++;
        if (custFetchCount == 1) {
          return ApiSuccess(
            PaginatedOrdersResult(
              items: [OrderModel.fromJson(OrdersFixtures.unpaidOrderJson)],
              page: 1,
              perPage: 20,
              total: 1,
              totalPages: 1,
            ),
          );
        }
        return ApiSuccess(
          PaginatedOrdersResult(
            items: const [],
            page: 1,
            perPage: 20,
            total: 0,
            totalPages: 0,
          ),
        );
      });

      await custCubit.selectTab(CustomerOrderTab.unpaid);
      expect(custCubit.state.orders, hasLength(1));

      when(() => repo.cancelCustomerOrder(orderId: 42, reason: null))
          .thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            code: 'ORDER_PAYMENT_EXPIRED',
            message: 'Pesanan sudah kedaluwarsa.',
            statusCode: 409,
          ),
        ),
      );
      final okExpired = await custCubit.cancelOrder(orderId: 42);
      expect(okExpired, isFalse);
      expect(custCubit.state.actionError, contains('kedaluwarsa'));
      expect(custCubit.state.orders, isEmpty);
      await custCubit.close();

      // OwnerCancellationsCubit rejectCancellation + error + race guard pindah tab
      final ownerCubit = OwnerCancellationsCubit(repo);
      when(
        () => repo.fetchOwnerCancellations(
          tab: OwnerCancellationTab.pending,
          page: 1,
          perPage: 20,
          query: '',
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      await ownerCubit.loadCancellations();

      when(() => repo.rejectCancellation(46)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(code: 'CONFLICT', message: 'Status sudah berubah'),
        ),
      );
      expect(await ownerCubit.rejectCancellation(46), isFalse);
      expect(ownerCubit.state.actionError, 'Status sudah berubah');

      // Race guard: pindah tab saat approve sedang in-flight tidak menimpa list tab baru
      final completer = Completer<ApiResult<OrderSummary>>();
      when(() => repo.approveCancellation(46)).thenAnswer((_) => completer.future);
      when(
        () => repo.fetchOwnerCancellations(
          tab: OwnerCancellationTab.refundCompleted,
          page: 1,
          perPage: 20,
          query: '',
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOrdersResult(
            items: [OrderModel.fromJson(OrdersFixtures.refundCompletedOrderJson)],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      final approveFuture = ownerCubit.approveCancellation(46);
      await ownerCubit.selectTab(OwnerCancellationTab.refundCompleted);
      completer.complete(
        ApiSuccess(
          OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson),
        ),
      );
      expect(await approveFuture, isTrue);
      expect(ownerCubit.state.activeTab, OwnerCancellationTab.refundCompleted);
      expect(ownerCubit.state.orders.single.id, 48);
      await ownerCubit.close();
    });
  });
}
