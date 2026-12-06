import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_cubit.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_status_page.dart';

import '../fixtures/payment_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockPaymentRepository extends Mock implements PaymentRepository {}

void main() {
  late _MockPaymentRepository repo;

  setUpAll(() async {
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockPaymentRepository();
  });

  testWidgets('Golden: PaymentStatusPage Waiting 60:00 (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    final cubit = PaymentStatusCubit(
      orderId: 42,
      repository: repo,
      clock: () => DateTime.utc(2026, 12, 7, 2, 0, 0),
    );
    await cubit.initialize(
      initialOrder: OrderModel.fromJson(PaymentFixtures.waitingOrderJson),
      autoOpenSnap: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: cubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/payment_waiting.png'),
    );
    await cubit.close();
  });

  testWidgets('Golden: PaymentStatusPage Success (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    final cubit = PaymentStatusCubit(
      orderId: 42,
      repository: repo,
      clock: () => DateTime.utc(2026, 12, 7, 2, 5, 0),
    );
    await cubit.initialize(
      initialOrder: OrderModel.fromJson(PaymentFixtures.paidOrderJson),
      autoOpenSnap: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: cubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/payment_success.png'),
    );
    await cubit.close();
  });

  testWidgets('Golden: PaymentStatusPage Failed Change Method (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    final cubit = PaymentStatusCubit(
      orderId: 42,
      repository: repo,
      clock: () => DateTime.utc(2026, 12, 7, 2, 10, 0),
    );
    await cubit.initialize(
      initialOrder: OrderModel.fromJson(PaymentFixtures.failedRetryableOrderJson),
      autoOpenSnap: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: cubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/payment_failed.png'),
    );
    await cubit.close();
  });
}
