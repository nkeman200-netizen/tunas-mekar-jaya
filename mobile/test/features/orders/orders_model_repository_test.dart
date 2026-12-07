import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_models.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

import '../../fixtures/orders_fixtures.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio dio;
  late OrdersRemoteDatasource datasource;
  late OrdersRepositoryImpl repository;

  setUp(() {
    dio = _MockDio();
    datasource = OrdersRemoteDatasource(dio);
    repository = OrdersRepositoryImpl(datasource);
  });

  group('OrderModel & OrdersModels', () {
    test('OrderModel memetakan shippedAt, completedAt, cancellationRequestedAt, & customer', () {
      final order = OrderModel.fromJson(OrdersFixtures.completedOrderJson);
      expect(order.status, 'completed');
      expect(order.trackingNumber, 'JP-99887766');
      expect(order.shippedAt, '2026-12-07T04:00:00Z');
      expect(order.completedAt, '2026-12-07T08:00:00Z');
      expect(order.customer, isNull);

      final adminOrder =
          OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson);
      expect(adminOrder.cancellationRequestedAt, '2026-12-07T03:30:00Z');
      expect(adminOrder.customer, isNotNull);
      expect(adminOrder.customer!.id, 7);
      expect(adminOrder.customer!.name, 'Rina Sari');
      expect(adminOrder.customer!.email, 'rina@contoh.id');
      expect(adminOrder.customer!.phone, '081234567890');
    });

    test('PaginatedOrdersResultModel menangani totalPages=0 (kosong) dan hasMore akurat', () {
      final emptyPage = PaginatedOrdersResultModel.fromJson({
        'data': <dynamic>[],
        'meta': {'page': 1, 'perPage': 20, 'total': 0, 'totalPages': 0},
      });
      expect(emptyPage.items, isEmpty);
      expect(emptyPage.totalPages, 0);
      expect(emptyPage.hasMore, isFalse);

      final page1 = PaginatedOrdersResultModel.fromJson({
        'data': [OrdersFixtures.unpaidOrderJson],
        'meta': {'page': 1, 'perPage': 20, 'total': 25, 'totalPages': 2},
      });
      expect(page1.items, hasLength(1));
      expect(page1.hasMore, isTrue);
    });

    test('BuyAgainResultModel memetakan addedItems, skippedItems, & cart', () {
      final result =
          BuyAgainResultModel.fromJson(OrdersFixtures.buyAgainPartialResultJson);
      expect(result.addedItems, hasLength(1));
      expect(result.addedItems.first.productId, 10);
      expect(result.addedItems.first.quantityAdded, 1);
      expect(result.addedItems.first.capped, isTrue);
      expect(result.skippedItems, hasLength(1));
      expect(result.skippedItems.first.reasonCode, 'PRODUCT_ARCHIVED');
      expect(result.cart.totalQuantity, 2);
    });
  });

  group('OrdersRemoteDatasource & OrdersRepositoryImpl', () {
    test('fetchCustomerOrders memangkas query q <= 100 char & memetakan ApiSuccess', () async {
      final longQuery = '  ${'a' * 130}  ';
      when(
        () => dio.get<dynamic>(
          '/orders',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/orders'),
          statusCode: 200,
          data: {
            'data': [OrdersFixtures.unpaidOrderJson],
            'meta': {'page': 1, 'perPage': 20, 'total': 1, 'totalPages': 1},
          },
        ),
      );

      final res = await repository.fetchCustomerOrders(
        tab: CustomerOrderTab.unpaid,
        page: 1,
        perPage: 20,
        query: longQuery,
      );

      expect(res, isA<ApiSuccess<PaginatedOrdersResult>>());
      final captured = verify(
        () => dio.get<dynamic>(
          '/orders',
          queryParameters: captureAny(named: 'queryParameters'),
        ),
      ).captured.single as Map<String, dynamic>;

      expect(captured['tab'], 'unpaid');
      expect((captured['q'] as String).length, 100);
    });

    test('updateAdminOrderStatus hanya mengirim tracking_number ketika status == shipped', () async {
      when(
        () => dio.patch<dynamic>(
          '/admin/orders/43/status',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/orders/43/status'),
          statusCode: 200,
          data: {'data': OrdersFixtures.processingPickupOrderJson},
        ),
      );

      await repository.updateAdminOrderStatus(
        orderId: 43,
        status: 'ready_for_pickup',
        trackingNumber: 'IGNORED',
      );

      final pickupBody = verify(
        () => dio.patch<dynamic>(
          '/admin/orders/43/status',
          data: captureAny(named: 'data'),
        ),
      ).captured.single as Map<String, dynamic>;
      expect(pickupBody, {'status': 'ready_for_pickup'});
      expect(pickupBody.containsKey('tracking_number'), isFalse);

      when(
        () => dio.patch<dynamic>(
          '/admin/orders/47/status',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/orders/47/status'),
          statusCode: 200,
          data: {'data': OrdersFixtures.shippedExpeditionOrderJson},
        ),
      );

      await repository.updateAdminOrderStatus(
        orderId: 47,
        status: 'shipped',
        trackingNumber: '  JP-99887766  ',
      );

      final shipBody = verify(
        () => dio.patch<dynamic>(
          '/admin/orders/47/status',
          data: captureAny(named: 'data'),
        ),
      ).captured.single as Map<String, dynamic>;
      expect(shipBody, {
        'status': 'shipped',
        'tracking_number': 'JP-99887766',
      });
    });

    test('sanitizeCustomerRedirect mengizinkan /orders/42 dan menolak ID 0 atau >18 digit', () {
      expect(sanitizeCustomerRedirect('/orders/42'), '/orders/42');
      expect(sanitizeCustomerRedirect('/orders/0'), AppRoutes.home);
      expect(
        sanitizeCustomerRedirect('/orders/1234567890123456789'),
        AppRoutes.home,
      );
    });

    test('OrderModel memetakan cancellation_reviewed_by & cancellation_reviewed_at', () {
      final order = OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson);
      expect(order.cancellationReviewedBy, 2);
      expect(order.cancellationReviewedAt, '2026-12-07T04:10:00Z');
      expect(order.refundStatus, 'pending');
    });

    test('cancelCustomerOrder, fetchOwnerCancellations, approve, reject, & markRefundCompleted mengirim payload sesuai OpenAPI E2-S8a', () async {
      when(
        () => dio.post<dynamic>('/orders/42/cancel', data: any(named: 'data')),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/orders/42/cancel'),
          statusCode: 200,
          data: {'data': OrdersFixtures.instantCancelledUnpaidOrderJson},
        ),
      );

      final cancelRes = await repository.cancelCustomerOrder(orderId: 42);
      expect(cancelRes, isA<ApiSuccess<OrderSummary>>());
      final cancelPayload = verify(
        () => dio.post<dynamic>(
          '/orders/42/cancel',
          data: captureAny(named: 'data'),
        ),
      ).captured.single as Map<String, dynamic>;
      expect(cancelPayload, isEmpty);

      when(
        () => dio.get<dynamic>(
          '/admin/owner/cancellations',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/owner/cancellations'),
          statusCode: 200,
          data: {
            'data': [OrdersFixtures.cancelRequestedAdminOrderJson],
            'meta': {'page': 1, 'perPage': 20, 'total': 1, 'totalPages': 1},
          },
        ),
      );

      final listRes = await repository.fetchOwnerCancellations(
        tab: OwnerCancellationTab.pending,
        query: 'Rina',
      );
      expect(listRes, isA<ApiSuccess<PaginatedOrdersResult>>());

      when(
        () => dio.post<dynamic>(
          '/admin/owner/cancellations/46/approve',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/owner/cancellations/46/approve'),
          statusCode: 200,
          data: {'data': OrdersFixtures.approvedRefundPendingOrderJson},
        ),
      );
      expect(
        await repository.approveCancellation(46),
        isA<ApiSuccess<OrderSummary>>(),
      );

      when(
        () => dio.post<dynamic>(
          '/admin/owner/cancellations/46/reject',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/owner/cancellations/46/reject'),
          statusCode: 200,
          data: {'data': OrdersFixtures.rejectedProcessingOrderJson},
        ),
      );
      expect(
        await repository.rejectCancellation(46),
        isA<ApiSuccess<OrderSummary>>(),
      );

      when(
        () => dio.patch<dynamic>(
          '/admin/owner/cancellations/46/refund',
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/admin/owner/cancellations/46/refund'),
          statusCode: 200,
          data: {'data': OrdersFixtures.refundCompletedOrderJson},
        ),
      );
      final refundRes = await repository.markRefundCompleted(46);
      expect(refundRes, isA<ApiSuccess<OrderSummary>>());
      final refundPayload = verify(
        () => dio.patch<dynamic>(
          '/admin/owner/cancellations/46/refund',
          data: captureAny(named: 'data'),
        ),
      ).captured.single as Map<String, dynamic>;
      expect(refundPayload, {'refund_status': 'completed'});
    });
  });
}
