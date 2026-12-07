import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_route_resolver.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_messaging_client.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_token_provider.dart';

/// Top-level background handler wajib ber-pragma agar tidak di-tree-shake saat release.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Abaikan secara aman jika konfigurasi native tidak tersedia di lingkungan tertentu.
  }
}

/// Inisialisasi Firebase secara aman (fail-safe ke Noop jika platform tidak dikonfigurasi).
Future<bool> initializeFirebaseSafely() async {
  if (kIsWeb) {
    return false;
  }
  final isMobilePlatform = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!isMobilePlatform) {
    return false;
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    return true;
  } catch (_) {
    return false;
  }
}

/// Implementasi nyata [PushMessagingClient] berbasis plugin `firebase_messaging`.
class FirebaseMessagingClientImpl implements PushMessagingClient {
  FirebaseMessagingClientImpl({FirebaseMessaging? messaging})
      : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;

  static IncomingPushMessage _mapRemoteMessage(RemoteMessage message) {
    return IncomingPushMessage(
      title: message.notification?.title ?? message.data['title']?.toString(),
      body: message.notification?.body ?? message.data['body']?.toString(),
      data: Map<String, dynamic>.from(message.data),
    );
  }

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Stream<IncomingPushMessage> get onForegroundMessage =>
      FirebaseMessaging.onMessage.map(_mapRemoteMessage);

  @override
  Stream<IncomingPushMessage> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp.map(_mapRemoteMessage);

  @override
  Future<IncomingPushMessage?> getInitialMessage() async {
    final msg = await _messaging.getInitialMessage();
    return msg == null ? null : _mapRemoteMessage(msg);
  }
}

/// Implementasi nyata [PushTokenProvider] dengan request izin 1x & perlindungan exception.
class FirebasePushTokenProvider implements PushTokenProvider {
  FirebasePushTokenProvider({
    required this.client,
    this.platformOverride,
    this.deviceNameOverride,
  });

  final PushMessagingClient client;
  final String? platformOverride;
  final String? deviceNameOverride;

  bool _permissionChecked = false;
  bool _permissionGranted = false;

  @override
  String get platform =>
      platformOverride ??
      NoopPushTokenProvider.resolveSupportedPlatform(
        isWeb: kIsWeb,
        targetPlatform: defaultTargetPlatform,
      );

  @override
  Future<String?> getToken() async {
    try {
      if (!_permissionChecked) {
        _permissionChecked = true;
        _permissionGranted = await client.requestPermission();
      }
      if (!_permissionGranted) {
        return null;
      }
      return await client.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> getDeviceName() async {
    if (deviceNameOverride != null) {
      return deviceNameOverride;
    }
    return switch (platform) {
      'android' => 'Android Device',
      'ios' => 'iOS Device',
      'web' => 'Web Browser',
      _ => 'Mobile Device',
    };
  }

  @override
  Stream<String> get onTokenRefresh => client.onTokenRefresh;

  @override
  Future<void> dispose() async {}
}

/// Memetakan payload push FCM mentah ke rute aman berbasis role (reuse whitelist resmi).
String? resolvePushMessageTargetRoute({
  required AuthUserRole role,
  required IncomingPushMessage message,
}) {
  final rawOrderId = message.data['order_id']?.toString().trim();
  final parsedOrderId = rawOrderId == null ? null : int.tryParse(rawOrderId);
  final rawType = message.data['type']?.toString().trim() ?? '';
  final rawDeepLink = message.data['deep_link']?.toString().trim();

  final syntheticItem = NotificationItem(
    id: 0,
    type: rawType,
    title: message.title ?? '',
    body: message.body ?? '',
    orderId: parsedOrderId,
    data: NotificationDataPayload(
      orderId: rawOrderId,
      orderCode: message.data['order_code']?.toString(),
      status: message.data['status']?.toString(),
      deepLink: rawDeepLink,
    ),
    isRead: false,
    readAt: null,
    createdAt: null,
  );

  return resolveNotificationTargetRoute(role: role, item: syntheticItem);
}
