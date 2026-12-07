import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_models.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/pages/notifications_inbox_page.dart';

import '../fixtures/notifications_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

void main() {
  late _MockNotificationsRepository repo;

  setUpAll(() async {
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockNotificationsRepository();
  });

  testWidgets('Golden: NotificationsInboxPage Populated (402x874 Light Mode)',
      (tester) async {
    configureGoldenViewport(tester);
    when(
      () => repo.fetchNotifications(
        page: 1,
        perPage: 20,
        unreadOnly: false,
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedNotificationsModel.fromJson(
          NotificationsFixtures.paginatedNotificationsJson,
        ),
      ),
    );

    final cubit = NotificationsInboxCubit(repo, initialUnreadCount: 1);
    await cubit.loadNotifications();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<NotificationsInboxCubit>.value(
          value: cubit,
          child: NotificationsInboxPage(
            userRole: AuthUserRole.customer,
            onBack: () {},
            onNavigateToTarget: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/notifications_inbox_populated.png'),
    );
    await cubit.close();
  });
}
