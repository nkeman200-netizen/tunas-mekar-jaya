import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';

/// Kontrak penyimpanan pasangan JWT terenkripsi dengan sessionEpoch monotonik.
abstract interface class TokenStorage {
  int get sessionEpoch;

  Future<String?> readAccessToken();

  Future<String?> readRefreshToken();

  /// Menyimpan sesi baru (login/register/changePassword) & menaikkan sessionEpoch secara sinkron.
  Future<void> saveTokens(AuthTokens tokens);

  /// Menyimpan hasil rotasi refresh dalam sesi yang SAMA (tidak menaikkan sessionEpoch).
  /// Mengembalikan `false` tanpa menulis jika `expectedEpoch` sudah basi (cross-session guard).
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  });

  /// Menghapus token sesi lokal & menaikkan sessionEpoch secara sinkron.
  Future<void> clearTokens();
}

/// Implementasi produksi berbasis FlutterSecureStorage dengan self-healing KeyStore.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String accessTokenKey = 'tmj_access_token';
  static const String refreshTokenKey = 'tmj_refresh_token';

  final FlutterSecureStorage _storage;
  int _sessionEpoch = 0;

  @override
  int get sessionEpoch => _sessionEpoch;

  @override
  Future<String?> readAccessToken() => _safeRead(accessTokenKey);

  @override
  Future<String?> readRefreshToken() => _safeRead(refreshTokenKey);

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    // Naikkan epoch secara sinkron SEBELUM await agar in-flight refresh lama langsung terblokir.
    final targetEpoch = ++_sessionEpoch;
    try {
      await _writePair(tokens, expectedEpoch: targetEpoch);
    } on PlatformException {
      if (_sessionEpoch != targetEpoch) {
        return;
      }
      await _safeDeleteAll(expectedEpoch: targetEpoch);
      if (_sessionEpoch != targetEpoch) {
        return;
      }
      await _writePair(tokens, expectedEpoch: targetEpoch);
    }
  }

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (expectedEpoch != _sessionEpoch) {
      return false;
    }
    try {
      await _writePair(tokens, expectedEpoch: expectedEpoch);
    } on PlatformException {
      if (expectedEpoch != _sessionEpoch) {
        return false;
      }
      await _safeDeleteAll(expectedEpoch: expectedEpoch);
      if (expectedEpoch != _sessionEpoch) {
        return false;
      }
      await _writePair(tokens, expectedEpoch: expectedEpoch);
    }
    return expectedEpoch == _sessionEpoch;
  }

  @override
  Future<void> clearTokens() async {
    // Naikkan epoch secara sinkron SEBELUM await & cek ulang di tiap batas await (C2 race guard).
    final targetEpoch = ++_sessionEpoch;
    try {
      if (_sessionEpoch != targetEpoch) {
        return;
      }
      await _storage.delete(key: accessTokenKey);
      if (_sessionEpoch != targetEpoch) {
        return;
      }
      await _storage.delete(key: refreshTokenKey);
    } on PlatformException {
      if (_sessionEpoch != targetEpoch) {
        return;
      }
      await _safeDeleteAll(expectedEpoch: targetEpoch);
    }
  }

  Future<String?> _safeRead(String key) async {
    try {
      final value = await _storage.read(key: key);
      if (value == null || value.isEmpty) {
        return null;
      }
      return value;
    } on PlatformException {
      final targetEpoch = ++_sessionEpoch;
      await _safeDeleteAll(expectedEpoch: targetEpoch);
      return null;
    }
  }

  Future<void> _writePair(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (_sessionEpoch != expectedEpoch) {
      return;
    }
    await _storage.write(key: accessTokenKey, value: tokens.accessToken);
    if (_sessionEpoch != expectedEpoch) {
      return;
    }
    await _storage.write(key: refreshTokenKey, value: tokens.refreshToken);
  }

  Future<void> _safeDeleteAll({int? expectedEpoch}) async {
    if (expectedEpoch != null && _sessionEpoch != expectedEpoch) {
      return;
    }
    try {
      await _storage.deleteAll();
    } on PlatformException {
      // Abaikan kegagalan deleteAll saat Android KeyStore korup agar tidak crash.
    }
  }
}
