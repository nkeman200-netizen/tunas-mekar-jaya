import 'dart:async';

import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_token_provider.dart';

/// Mengelola sinkronisasi device token FCM dengan lifecycle sesi tanpa mengekspos token ke log.
class DeviceTokenSyncCoordinator {
  DeviceTokenSyncCoordinator({
    required this._repository,
    required this._tokenProvider,
  }) {
    _refreshSub = _tokenProvider.onTokenRefresh.listen(_onTokenRefreshed);
  }

  final NotificationsRepository _repository;
  final PushTokenProvider _tokenProvider;
  StreamSubscription<String>? _refreshSub;

  int? _activeUserId;
  int? _lastSyncedUserId;
  String? _lastSyncedToken;
  int _syncSeq = 0;

  static final RegExp _tokenPattern = RegExp(r'^\S{32,512}$');
  static final RegExp _controlChars = RegExp(r'[\x00-\x1F\x7F]');

  Future<void> syncForUser({required int userId}) async {
    if (userId <= 0) {
      return;
    }

    _activeUserId = userId;
    final rawToken = await _tokenProvider.getToken();
    if (_activeUserId != userId) {
      return;
    }
    final validToken = _sanitizeToken(rawToken);
    if (validToken == null) {
      return;
    }

    if (_lastSyncedUserId == userId && _lastSyncedToken == validToken) {
      return;
    }

    await _registerTokenForUser(userId: userId, token: validToken);
  }

  Future<void> deactivateBeforeLogout() async {
    final tokenToDisable = _lastSyncedToken ??
        _sanitizeToken(await _tokenProvider.getToken().catchError((_) => null));

    clearSessionTracking();

    if (tokenToDisable == null) {
      return;
    }

    try {
      await _repository
          .deactivateDeviceToken(tokenToDisable)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Non-blocking: kegagalan jaringan atau timeout tidak boleh menghalangi logout.
    }
  }

  void clearSessionTracking() {
    _syncSeq++;
    _activeUserId = null;
    _lastSyncedUserId = null;
    _lastSyncedToken = null;
  }

  Future<void> _onTokenRefreshed(String rawToken) async {
    final userId = _activeUserId;
    if (userId == null || userId <= 0) {
      return;
    }

    final validToken = _sanitizeToken(rawToken);
    if (validToken == null) {
      return;
    }

    await _registerTokenForUser(userId: userId, token: validToken);
  }

  Future<void> _registerTokenForUser({
    required int userId,
    required String token,
  }) async {
    final seq = ++_syncSeq;
    final platform = _normalizePlatform(_tokenProvider.platform);
    final rawDeviceName = await _tokenProvider.getDeviceName().catchError((_) => null);
    final deviceName = _sanitizeDeviceName(rawDeviceName);

    if (seq != _syncSeq || _activeUserId != userId) {
      return;
    }

    final result = await _repository.registerDeviceToken(
      token: token,
      platform: platform,
      deviceName: deviceName,
    );

    if (seq != _syncSeq || _activeUserId != userId) {
      return;
    }

    if (result is ApiSuccess) {
      _lastSyncedUserId = userId;
      _lastSyncedToken = token;
    }
  }

  String? _sanitizeToken(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (!_tokenPattern.hasMatch(trimmed) || _controlChars.hasMatch(trimmed)) {
      return null;
    }
    return trimmed;
  }

  String _normalizePlatform(String raw) {
    final normalized = raw.trim().toLowerCase();
    return switch (normalized) {
      'android' || 'ios' || 'web' => normalized,
      _ => 'other',
    };
  }

  String? _sanitizeDeviceName(String? raw) {
    if (raw == null) {
      return null;
    }
    final cleaned = raw
        .replaceAll(_controlChars, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) {
      return null;
    }
    return cleaned.length <= 100 ? cleaned : cleaned.substring(0, 100);
  }

  Future<void> dispose() async {
    await _refreshSub?.cancel();
    await _tokenProvider.dispose();
  }
}
