import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/firebase_push_token_provider.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_messaging_client.dart';

class _MockPushMessagingClient extends Mock implements PushMessagingClient {}

void main() {
  group('FirebasePushTokenProvider', () {
    late _MockPushMessagingClient client;
    late StreamController<String> refreshController;
    late StreamController<IncomingPushMessage> foregroundController;
    late StreamController<IncomingPushMessage> openedController;

    setUp(() {
      client = _MockPushMessagingClient();
      refreshController = StreamController<String>.broadcast();
      foregroundController = StreamController<IncomingPushMessage>.broadcast();
      openedController = StreamController<IncomingPushMessage>.broadcast();

      when(() => client.onTokenRefresh).thenAnswer((_) => refreshController.stream);
      when(() => client.onForegroundMessage)
          .thenAnswer((_) => foregroundController.stream);
      when(() => client.onMessageOpenedApp)
          .thenAnswer((_) => openedController.stream);
    });

    tearDown(() async {
      await refreshController.close();
      await foregroundController.close();
      await openedController.close();
    });

    test('requests permission once and returns token when granted', () async {
      when(() => client.requestPermission()).thenAnswer((_) async => true);
      when(() => client.getToken()).thenAnswer(
        (_) async => 'fcm_token_valid_1234567890_abcdefghijklmnopqrstuvwxyz',
      );

      final provider = FirebasePushTokenProvider(
        client: client,
        platformOverride: 'android',
        deviceNameOverride: 'Android Device',
      );

      final first = await provider.getToken();
      final second = await provider.getToken();

      expect(first, 'fcm_token_valid_1234567890_abcdefghijklmnopqrstuvwxyz');
      expect(second, 'fcm_token_valid_1234567890_abcdefghijklmnopqrstuvwxyz');
      expect(provider.platform, 'android');
      expect(await provider.getDeviceName(), 'Android Device');
      verify(() => client.requestPermission()).called(1);
      verify(() => client.getToken()).called(2);
    });

    test('returns null safely when permission denied', () async {
      when(() => client.requestPermission()).thenAnswer((_) async => false);

      final provider = FirebasePushTokenProvider(
        client: client,
        platformOverride: 'android',
      );

      final token = await provider.getToken();

      expect(token, isNull);
      verifyNever(() => client.getToken());
    });

    test('returns null safely when client throws exception', () async {
      when(() => client.requestPermission()).thenThrow(Exception('no gms'));

      final provider = FirebasePushTokenProvider(
        client: client,
        platformOverride: 'android',
      );

      final token = await provider.getToken();

      expect(token, isNull);
    });

    test('forwards onTokenRefresh stream events', () async {
      final provider = FirebasePushTokenProvider(
        client: client,
        platformOverride: 'android',
      );
      final received = <String>[];
      final sub = provider.onTokenRefresh.listen(received.add);

      refreshController.add('rotated_token_1234567890_abcdefghijklmnopqrstuvwxyz');
      await Future<void>.delayed(Duration.zero);

      expect(received, ['rotated_token_1234567890_abcdefghijklmnopqrstuvwxyz']);
      await sub.cancel();
      await provider.dispose();
    });
  });

  group('resolvePushMessageTargetRoute', () {
    test('routes customer push message with valid order_id to customer detail', () {
      const msg = IncomingPushMessage(
        title: 'Pesanan Dikirim',
        body: 'Resi JNE12345',
        data: <String, dynamic>{
          'order_id': '42',
          'type': 'order_shipped',
        },
      );

      expect(
        resolvePushMessageTargetRoute(role: AuthUserRole.customer, message: msg),
        AppRoutes.customerOrderDetailPath(42),
      );
    });

    test('routes owner cancellation_requested to owner cancellations center', () {
      const msg = IncomingPushMessage(
        title: 'Ajuan Pembatalan Baru',
        body: 'Pesanan TMJ-042 meminta batal',
        data: <String, dynamic>{
          'order_id': '42',
          'type': 'cancellation_requested',
          'deep_link': AppRoutes.adminOwnerCancellations,
        },
      );

      expect(
        resolvePushMessageTargetRoute(role: AuthUserRole.owner, message: msg),
        AppRoutes.adminOwnerCancellations,
      );
    });

    test('blocks staff from owner cancellations deep_link and routes to admin order detail', () {
      const msg = IncomingPushMessage(
        title: 'Ajuan Pembatalan Baru',
        body: 'Pesanan TMJ-042 meminta batal',
        data: <String, dynamic>{
          'order_id': '42',
          'type': 'cancellation_requested',
          'deep_link': AppRoutes.adminOwnerCancellations,
        },
      );

      expect(
        resolvePushMessageTargetRoute(role: AuthUserRole.staff, message: msg),
        AppRoutes.adminOrderDetailPath(42),
      );
    });

    test('returns null when payload has no valid order_id or allowed route', () {
      const msg = IncomingPushMessage(
        title: 'Info Toko',
        body: 'Promo akhir pekan',
        data: <String, dynamic>{'deep_link': '/malicious/path'},
      );

      expect(
        resolvePushMessageTargetRoute(role: AuthUserRole.customer, message: msg),
        isNull,
      );
    });
  });
}
