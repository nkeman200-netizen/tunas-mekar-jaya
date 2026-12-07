import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/device_token_sync_coordinator.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_models.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_route_resolver.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_token_provider.dart';

import '../fixtures/notifications_fixtures.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

class _FakePushTokenProvider implements PushTokenProvider {
  _FakePushTokenProvider({
    this.token,
    this.platform = 'android',
    this.deviceName = 'Pixel 7',
  });

  String? token;
  @override
  final String platform;
  final String? deviceName;
  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  void emitRefresh(String newToken) {
    token = newToken;
    _controller.add(newToken);
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Future<String?> getDeviceName() async => deviceName;

  @override
  Stream<String> get onTokenRefresh => _controller.stream;

  @override
  Future<void> dispose() => _controller.close();
}

void main() {
  group('Notifications Models & PaginationMeta', () {
    test('parses PaginatedNotifications camelCase meta and nullable data safely',
        () {
      final page = PaginatedNotificationsModel.fromJson(
        NotificationsFixtures.paginatedNotificationsJson,
      );
      expect(page.items, hasLength(2));
      expect(page.page, 1);
      expect(page.perPage, 20);
      expect(page.total, 2);
      expect(page.totalPages, 1);
      expect(page.items.first.isRead, isFalse);
      expect(page.items.first.orderId, 42);
      expect(page.items.first.data?.orderCode, 'TMJ-2026-0042');

      final nullDataItem = NotificationItemModel.fromJson({
        'id': 9,
        'order_id': null,
        'type': 'order_completed',
        'title': 'Selesai',
        'body': 'Terima kasih',
        'data': null,
        'is_read': true,
        'read_at': null,
        'created_at': '2026-12-07T05:00:00+00:00',
      });
      expect(nullDataItem.orderId, isNull);
      expect(nullDataItem.data, isNull);
    });
  });

  group('resolveNotificationTargetRoute (Role-Scoped Whitelist)', () {
    test('blocks raw untrusted deep_link and isolates Staff from owner route',
        () {
      final maliciousItem = NotificationItem(
        id: 1,
        orderId: 77,
        type: 'cancellation_requested',
        title: 'Test',
        body: 'Body',
        data: const NotificationDataPayload(
          orderId: '77',
          deepLink: 'https://evil.example/phish',
        ),
        isRead: false,
        readAt: null,
        createdAt: DateTime.utc(2026, 12, 7),
      );

      expect(
        resolveNotificationTargetRoute(
          role: AuthUserRole.customer,
          item: maliciousItem,
        ),
        AppRoutes.customerOrderDetailPath(77),
      );
      expect(
        resolveNotificationTargetRoute(
          role: AuthUserRole.owner,
          item: maliciousItem,
        ),
        AppRoutes.adminOwnerCancellations,
      );
      // Staff TIDAK pernah diarahkan ke /admin/owner/cancellations
      expect(
        resolveNotificationTargetRoute(
          role: AuthUserRole.staff,
          item: maliciousItem,
        ),
        AppRoutes.adminOrderDetailPath(77),
      );

      final noOrder = NotificationItem(
        id: 2,
        orderId: null,
        type: 'payment_paid',
        title: 'No Order',
        body: 'Body',
        data: null,
        isRead: false,
        readAt: null,
        createdAt: DateTime.utc(2026, 12, 7),
      );
      expect(
        resolveNotificationTargetRoute(
          role: AuthUserRole.customer,
          item: noOrder,
        ),
        isNull,
      );
    });
  });

  group('DeviceTokenSyncCoordinator', () {
    test('deduplicates repeated user syncs, maps desktop platform to other, and deactivates on logout',
        () async {
      final repo = _MockNotificationsRepository();
      final provider = _FakePushTokenProvider(
        token: 'fcm-valid-device-token-0123456789abcdefghijklmnopqrstuvwxyz',
        platform: 'windows',
        deviceName: 'Win\nDesktop\tTest',
      );

      when(
        () => repo.registerDeviceToken(
          token: any(named: 'token'),
          platform: any(named: 'platform'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          DeviceTokenStatus(
            id: 1,
            platform: 'other',
            deviceName: 'Win Desktop Test',
            isActive: true,
            lastSeenAt: DateTime.utc(2026, 12, 7),
          ),
        ),
      );
      when(() => repo.deactivateDeviceToken(any()))
          .thenAnswer((_) async => const ApiSuccess(true));

      final coordinator = DeviceTokenSyncCoordinator(
        repository: repo,
        tokenProvider: provider,
      );

      await coordinator.syncForUser(userId: 10);
      // Edit profil memicu syncForUser dengan userId & token sama -> tidak kirim ulang
      await coordinator.syncForUser(userId: 10);

      verify(
        () => repo.registerDeviceToken(
          token: 'fcm-valid-device-token-0123456789abcdefghijklmnopqrstuvwxyz',
          platform: 'other',
          deviceName: 'Win Desktop Test',
        ),
      ).called(1);

      // Token refresh mengirim token baru ke server
      provider.emitRefresh(
        'fcm-refreshed-device-token-0123456789abcdefghijklmnopqrstuvwxyz',
      );
      await Future<void>.delayed(Duration.zero);
      verify(
        () => repo.registerDeviceToken(
          token:
              'fcm-refreshed-device-token-0123456789abcdefghijklmnopqrstuvwxyz',
          platform: 'other',
          deviceName: 'Win Desktop Test',
        ),
      ).called(1);

      await coordinator.deactivateBeforeLogout();
      verify(
        () => repo.deactivateDeviceToken(
          'fcm-refreshed-device-token-0123456789abcdefghijklmnopqrstuvwxyz',
        ),
      ).called(1);

      await coordinator.dispose();
    });
  });
}
