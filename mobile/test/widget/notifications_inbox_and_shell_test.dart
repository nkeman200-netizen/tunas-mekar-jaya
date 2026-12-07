import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_models.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/pages/notifications_inbox_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';

import '../fixtures/notifications_fixtures.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockHealthRepository extends Mock implements HealthRepository {}

class _MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late _MockNotificationsRepository repo;

  setUp(() {
    repo = _MockNotificationsRepository();
  });

  group('NotificationsInboxPage 5 States', () {
    testWidgets('renders Populated, tap marks read & triggers target route',
        (tester) async {
      String? navigatedTo;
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
      when(() => repo.markAsRead(101)).thenAnswer(
        (_) async => ApiSuccess(
          NotificationMarkReadResultModel.fromJson(
            NotificationsFixtures.markReadSuccessJson['data']
                as Map<String, dynamic>,
          ),
        ),
      );

      final inboxCubit = NotificationsInboxCubit(repo);
      await inboxCubit.loadNotifications();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<NotificationsInboxCubit>.value(
            value: inboxCubit,
            child: NotificationsInboxPage(
              userRole: AuthUserRole.customer,
              onBack: () {},
              onNavigateToTarget: (route) => navigatedTo = route,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('Pesanan Dikirim (TMJ-2026-0042)'), findsOneWidget);
      expect(find.text('Tandai Semua'), findsOneWidget);

      await tester.tap(find.text('Pesanan Dikirim (TMJ-2026-0042)'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      verify(() => repo.markAsRead(101)).called(1);
      expect(navigatedTo, AppRoutes.customerOrderDetailPath(42));
      await inboxCubit.close();
    });

    testWidgets('renders Empty and Error states with retry CTA',
        (tester) async {
      when(
        () => repo.fetchNotifications(
          page: 1,
          perPage: 20,
          unreadOnly: false,
        ),
      ).thenAnswer(
        (_) async => const ApiError(
          NetworkFailure(message: 'Gagal memuat kotak masuk.'),
        ),
      );

      final inboxCubit = NotificationsInboxCubit(repo);
      await inboxCubit.loadNotifications();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<NotificationsInboxCubit>.value(
            value: inboxCubit,
            child: NotificationsInboxPage(
              userRole: AuthUserRole.customer,
              onBack: () {},
              onNavigateToTarget: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('Gagal memuat kotak masuk.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Retry -> sukses kosong -> tampil Empty state
      when(
        () => repo.fetchNotifications(
          page: 1,
          perPage: 20,
          unreadOnly: false,
        ),
      ).thenAnswer(
        (_) async => const ApiSuccess(
          PaginatedNotifications(
            items: [],
            page: 1,
            perPage: 20,
            total: 0,
            totalPages: 0,
          ),
        ),
      );

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('Belum Ada Notifikasi'), findsOneWidget);
      expect(find.text('Muat Ulang'), findsOneWidget);
      await inboxCubit.close();
    });
  });

  group('Shell Unread Badges & Router Guard for Owner', () {
    testWidgets(
        'CustomerShellPage and AdminShellPage display unread count badge safely',
        (tester) async {
      when(() => repo.fetchUnreadCount())
          .thenAnswer((_) async => const ApiSuccess(105));
      final unreadCubit = UnreadNotificationsCubit(repo);
      await unreadCubit.loadUnreadCount(userId: 1);

      final authRepo = _MockAuthRepository();
      final tokenStorage = _MockTokenStorage();
      when(() => tokenStorage.sessionEpoch).thenReturn(0);
      final expiry = SessionExpiryNotifier();
      final sessionCubit = AuthSessionCubit(
        repository: authRepo,
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: expiry,
        minSplashDuration: Duration.zero,
      );
      sessionCubit.onAuthenticated(
        const AuthUser(
          id: 1,
          name: 'Sari Customer',
          email: 'sari@example.com',
          role: AuthUserRole.customer,
          isActive: true,
          createdAt: '2026-12-07T00:00:00Z',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MultiBlocProvider(
            providers: [
              BlocProvider<AuthSessionCubit>.value(value: sessionCubit),
              BlocProvider<UnreadNotificationsCubit>.value(value: unreadCubit),
            ],
            child: CustomerShellPage(
              currentIndex: 0,
              onSelectTab: (_) {},
              onOpenCart: () {},
              onOpenNotifications: () {},
              onLogin: (_) {},
              onRegister: (_) {},
              onChangePassword: () {},
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(find.text('99+'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<UnreadNotificationsCubit>.value(
            value: unreadCubit,
            child: AdminShellPage(
              user: const AuthUser(
                id: 9,
                name: 'Pak Hendra',
                email: 'owner@example.com',
                role: AuthUserRole.owner,
                isActive: true,
                createdAt: '2026-12-07T00:00:00Z',
              ),
              currentPath: AppRoutes.admin,
              onSelectModule: (_) {},
              onChangePassword: () {},
              onLogout: () {},
              onOpenNotifications: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(find.byTooltip('Notifikasi'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await unreadCubit.close();
      unawaited(sessionCubit.close());
      unawaited(expiry.dispose());
    });

    testWidgets('Owner can open /notifications without being bounced to /admin',
        (tester) async {
      final authRepo = _MockAuthRepository();
      final healthRepo = _MockHealthRepository();
      final tokenStorage = _MockTokenStorage();
      const ownerUser = AuthUser(
        id: 9,
        name: 'Pak Hendra',
        email: 'owner@example.com',
        role: AuthUserRole.owner,
        isActive: true,
        createdAt: '2026-12-07T00:00:00Z',
      );
      when(() => tokenStorage.sessionEpoch).thenReturn(0);
      when(() => tokenStorage.readAccessToken())
          .thenAnswer((_) async => 'access-token-owner');
      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => 'refresh-token-owner');
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => const ApiSuccess(ownerUser));
      when(() => repo.fetchUnreadCount())
          .thenAnswer((_) async => const ApiSuccess(1));
      when(
        () => repo.fetchNotifications(
          page: 1,
          perPage: 20,
          unreadOnly: false,
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedNotifications(
            items: [
              NotificationItemModel.fromJson(
                NotificationsFixtures.ownerCancelReqNotificationJson,
              ),
            ],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('owner_notifications_route'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          notificationsRepository: repo,
          tokenStorage: tokenStorage,
          minSplashDuration: Duration.zero,
          initialLocation: AppRoutes.notifications,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text('Pengajuan Batal Pesanan TMJ-2026-0055'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
        'AdminShellPage Staff 402x874 displays badge without overflow & Staff tapping cancel_requested goes to /admin/orders/55 with single failure SnackBar',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(402, 874));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.fetchUnreadCount())
          .thenAnswer((_) async => const ApiSuccess(120));
      final unreadCubit = UnreadNotificationsCubit(repo);
      await unreadCubit.loadUnreadCount(userId: 5);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<UnreadNotificationsCubit>.value(
            value: unreadCubit,
            child: AdminShellPage(
              user: const AuthUser(
                id: 5,
                name: 'Rina Staff',
                email: 'staff@example.com',
                role: AuthUserRole.staff,
                isActive: true,
                createdAt: '2026-12-07T00:00:00Z',
              ),
              currentPath: AppRoutes.admin,
              onSelectModule: (_) {},
              onChangePassword: () {},
              onLogout: () {},
              onOpenNotifications: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Staff Operasional'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);
      expect(tester.takeException(), isNull);

      when(
        () => repo.fetchNotifications(
          page: 1,
          perPage: 20,
          unreadOnly: false,
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedNotifications(
            items: [
              NotificationItemModel.fromJson(
                NotificationsFixtures.ownerCancelReqNotificationJson,
              ),
            ],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.markAsRead(105)).thenAnswer(
        (_) async => const ApiError(
          NetworkFailure(message: 'Gagal menyimpan status dibaca.'),
        ),
      );

      final inboxCubit = NotificationsInboxCubit(repo, initialUnreadCount: 1);
      await inboxCubit.loadNotifications();
      String? staffNavigatedRoute;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<NotificationsInboxCubit>.value(
            value: inboxCubit,
            child: NotificationsInboxPage(
              userRole: AuthUserRole.staff,
              onBack: () {},
              onNavigateToTarget: (r) => staffNavigatedRoute = r,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pengajuan Batal Pesanan TMJ-2026-0055'));
      await tester.pumpAndSettle();

      expect(staffNavigatedRoute, '/admin/orders/55');
      expect(find.text('Gagal menyimpan status dibaca.'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);

      await inboxCubit.close();
      await unreadCubit.close();
    });
  });
}
