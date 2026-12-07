import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/owner_cancellations_page.dart';

import '../fixtures/orders_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

void main() {
  late _MockOrdersRepository repo;

  setUpAll(() async {
    registerFallbackValue(OwnerCancellationTab.pending);
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockOrdersRepository();
  });

  testWidgets('Golden: OwnerCancellationsPage Pending (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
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
          items: [
            OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson),
          ],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );

    final cubit = OwnerCancellationsCubit(repo);
    await cubit.loadCancellations();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<OwnerCancellationsCubit>.value(
          value: cubit,
          child: OwnerCancellationsPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/owner_cancellations_pending.png'),
    );
    await cubit.close();
  });
}
