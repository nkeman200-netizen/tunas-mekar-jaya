import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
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
  });
}
