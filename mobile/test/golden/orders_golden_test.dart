import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_orders_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_orders_page.dart';

import '../fixtures/orders_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

void main() {
  late _MockOrdersRepository repo;

  setUpAll(() async {
    registerFallbackValue(CustomerOrderTab.all);
    registerFallbackValue(AdminOrderTab.all);
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockOrdersRepository();
  });

  testWidgets('Golden: CustomerOrdersPage Populated (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    when(
      () => repo.fetchCustomerOrders(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [
            OrderModel.fromJson(OrdersFixtures.unpaidOrderJson),
            OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson),
            OrderModel.fromJson(OrdersFixtures.completedOrderJson),
          ],
          page: 1,
          perPage: 20,
          total: 3,
          totalPages: 1,
        ),
      ),
    );

    final cubit = CustomerOrdersCubit(repo);
    await cubit.loadOrders();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          appBar: AppBar(title: const Text('Pesanan')),
          body: BlocProvider<CustomerOrdersCubit>.value(
            value: cubit,
            child: CustomerOrdersPage(
              onOpenDetail: (_) {},
              onPayOrder: (_) {},
              onExploreCatalog: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/customer_orders_list.png'),
    );
    await cubit.close();
  });

  testWidgets('Golden: CustomerOrderDetailPage Shipped (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    when(() => repo.fetchCustomerOrderDetail(44)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson),
      ),
    );

    final cubit = CustomerOrderDetailCubit(orderId: 44, repository: repo);
    await cubit.loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<CustomerOrderDetailCubit>.value(
          value: cubit,
          child: CustomerOrderDetailPage(
            onBack: () {},
            onPayOrder: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/customer_order_detail.png'),
    );
    await cubit.close();
  });

  testWidgets('Golden: AdminOrdersPage Populated (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    when(
      () => repo.fetchAdminOrders(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [
            OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
            OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson),
          ],
          page: 1,
          perPage: 20,
          total: 2,
          totalPages: 1,
        ),
      ),
    );

    final cubit = AdminOrdersCubit(repo);
    await cubit.loadOrders();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<AdminOrdersCubit>.value(
          value: cubit,
          child: AdminOrdersPage(
            onBack: () {},
            onOpenDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/admin_orders_list.png'),
    );
    await cubit.close();
  });

  testWidgets('Golden: AdminOrderDetailPage Ship Dialog (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    when(() => repo.fetchAdminOrderDetail(47)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
      ),
    );

    final cubit = AdminOrderDetailCubit(orderId: 47, repository: repo);
    await cubit.loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<AdminOrderDetailCubit>.value(
          value: cubit,
          child: AdminOrderDetailPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Kirim & Input Resi'));
    await tester.tap(find.text('Kirim & Input Resi'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/admin_order_detail_ship_dialog.png'),
    );
    await cubit.close();
  });
}
