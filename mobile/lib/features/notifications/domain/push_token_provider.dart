import 'dart:async';

import 'package:flutter/foundation.dart';

/// Abstraksi sumber token FCM perangkat.
/// Default memakai [NoopPushTokenProvider] saat konfigurasi Firebase native belum dipasang.
abstract class PushTokenProvider {
  String get platform;

  Future<String?> getToken();

  Future<String?> getDeviceName();

  Stream<String> get onTokenRefresh;

  Future<void> dispose();
}

class NoopPushTokenProvider implements PushTokenProvider {
  const NoopPushTokenProvider();

  @override
  String get platform => resolveSupportedPlatform(
        isWeb: kIsWeb,
        targetPlatform: defaultTargetPlatform,
      );

  @override
  Future<String?> getToken() async => null;

  @override
  Future<String?> getDeviceName() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream<String>.empty();

  @override
  Future<void> dispose() async {}

  static String resolveSupportedPlatform({
    required bool isWeb,
    required TargetPlatform targetPlatform,
  }) {
    if (isWeb) {
      return 'web';
    }
    return switch (targetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'other',
    };
  }
}
