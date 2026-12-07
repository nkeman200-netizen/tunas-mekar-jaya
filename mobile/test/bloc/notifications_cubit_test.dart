import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_models.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_state.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';

import '../fixtures/notifications_fixtures.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

void main() {
  late _MockNotificationsRepository repo;

  setUp(() {
    repo = _MockNotificationsRepository();
  });

  group('UnreadNotificationsCubit', () {
    test('prevents stale overwrite when applyUnreadCount arrives during slow fetch',
        () async {
      final completer = Completer<ApiResult<int>>();
      when(() => repo.fetchUnreadCount()).thenAnswer((_) => completer.future);

      final cubit = UnreadNotificationsCubit(repo);
      final slowLoad = cubit.loadUnreadCount(userId: 5);

      // User sudah baca semua notifikasi sebelum fetch lama selesai pulang
      cubit.applyUnreadCount(0, userId: 5);
      expect(cubit.state.unreadCount, 0);

      completer.complete(const ApiSuccess(4));
      await slowLoad;

      // Tidak boleh tertimpa menjadi 4!
      expect(cubit.state.unreadCount, 0);
      await cubit.close();
    });

    test('enforces 15-second cooldown on refreshIfDue', () async {
      var now = DateTime.utc(2026, 12, 7, 10, 0, 0);
      when(() => repo.fetchUnreadCount())
          .thenAnswer((_) async => const ApiSuccess(2));

      final cubit = UnreadNotificationsCubit(repo, clock: () => now);
      await cubit.loadUnreadCount(userId: 5);
      await cubit.refreshIfDue(userId: 5); // 0 detik -> di-skip
      now = now.add(const Duration(seconds: 16));
      await cubit.refreshIfDue(userId: 5); // >15 detik -> fetch ulang

      verify(() => repo.fetchUnreadCount()).called(2);
      await cubit.close();
    });
  });

  group('NotificationsInboxCubit', () {
    blocTest<NotificationsInboxCubit, NotificationsInboxState>(
      'loads paginated notifications, keeps marked-read item visible in unread tab, and syncs UnreadNotificationsCubit',
      build: () {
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
        when(
          () => repo.fetchNotifications(
            page: 1,
            perPage: 20,
            unreadOnly: true,
          ),
        ).thenAnswer(
          (_) async => ApiSuccess(
            PaginatedNotifications(
              items: [
                NotificationItemModel.fromJson(
                  NotificationsFixtures.unreadCustomerNotificationJson,
                ),
              ],
              page: 1,
              perPage: 20,
              total: 1,
              totalPages: 1,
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
        when(() => repo.markAllAsRead()).thenAnswer(
          (_) async => ApiSuccess(
            NotificationMarkAllReadResultModel.fromJson(
              NotificationsFixtures.markAllReadSuccessJson['data']
                  as Map<String, dynamic>,
            ),
          ),
        );

        final unreadCubit = UnreadNotificationsCubit(repo);
        unreadCubit.applyUnreadCount(3);
        return NotificationsInboxCubit(
          repo,
          unreadCubit: unreadCubit,
        );
      },
      act: (cubit) async {
        await cubit.loadNotifications();
        await cubit.switchTab(NotificationInboxTab.unread);
        await cubit.markAsRead(101);
        await cubit.markAllRead();
      },
      verify: (cubit) {
        expect(cubit.state.tab, NotificationInboxTab.unread);
        // Item 101 tetap dipertahankan di list tab Belum Dibaca dengan status isRead = true (anti offset bug F4)
        expect(cubit.state.items, hasLength(1));
        expect(cubit.state.items.first.isRead, isTrue);
        expect(cubit.state.unreadCount, 0);
        verify(() => repo.markAsRead(101)).called(1);
        verify(() => repo.markAllAsRead()).called(1);
      },
    );

    blocTest<NotificationsInboxCubit, NotificationsInboxState>(
      'emits failure when initial load fails',
      build: () {
        when(
          () => repo.fetchNotifications(
            page: 1,
            perPage: 20,
            unreadOnly: false,
          ),
        ).thenAnswer(
          (_) async => const ApiError(
            NetworkFailure(message: 'Koneksi internet bermasalah.'),
          ),
        );
        return NotificationsInboxCubit(repo);
      },
      act: (cubit) => cubit.loadNotifications(),
      verify: (cubit) {
        expect(cubit.state.isLoading, isFalse);
        expect(cubit.state.failure?.message, 'Koneksi internet bermasalah.');
      },
    );

    blocTest<NotificationsInboxCubit, NotificationsInboxState>(
      'syncs unreadCount on All tab when totalPages <= 1 and deduplicates loadMore items',
      build: () {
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
                  NotificationsFixtures.unreadCustomerNotificationJson,
                ),
              ],
              page: 1,
              perPage: 20,
              total: 2,
              totalPages: 2,
            ),
          ),
        );
        when(
          () => repo.fetchNotifications(
            page: 2,
            perPage: 20,
            unreadOnly: false,
          ),
        ).thenAnswer(
          (_) async => ApiSuccess(
            PaginatedNotifications(
              items: [
                NotificationItemModel.fromJson(
                  NotificationsFixtures.unreadCustomerNotificationJson,
                ),
                NotificationItemModel.fromJson(
                  NotificationsFixtures.readCustomerNotificationJson,
                ),
              ],
              page: 2,
              perPage: 20,
              total: 2,
              totalPages: 2,
            ),
          ),
        );

        final unreadCubit = UnreadNotificationsCubit(repo);
        return NotificationsInboxCubit(
          repo,
          unreadCubit: unreadCubit,
        );
      },
      act: (cubit) async {
        await cubit.loadNotifications();
        await cubit.loadMore();
      },
      verify: (cubit) {
        expect(cubit.state.unreadCount, 1);
        expect(cubit.state.items, hasLength(2));
        expect(cubit.state.items.map((e) => e.id).toList(), [101, 100]);
        expect(cubit.state.page, 2);
      },
    );

    blocTest<NotificationsInboxCubit, NotificationsInboxState>(
      'syncs single-page All tab unread count accurately when initialUnreadCount was 0',
      build: () {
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
        return NotificationsInboxCubit(repo, initialUnreadCount: 0);
      },
      act: (cubit) => cubit.loadNotifications(),
      verify: (cubit) {
        expect(cubit.state.unreadCount, 1);
      },
    );
  });
}
