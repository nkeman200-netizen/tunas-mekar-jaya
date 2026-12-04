import 'package:flutter/foundation.dart';

/// Konfigurasi lingkungan aplikasi via `--dart-define`.
class AppConfig {
  const AppConfig._();

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  static String get apiBaseUrl => validateBaseUrl(
        _rawApiBaseUrl,
        isReleaseMode: kReleaseMode,
      );

  /// Menormalisasi trailing slashes, memvalidasi skema/host URI, dan memblokir HTTP polos pada build rilis.
  static String validateBaseUrl(
    String rawUrl, {
    required bool isReleaseMode,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      throw StateError('API_BASE_URL tidak boleh kosong.');
    }

    final normalized = trimmed.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);

    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw StateError('API_BASE_URL bukan URL valid (diterima: $normalized).');
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw StateError(
        'API_BASE_URL hanya mendukung skema http/https (diterima: $scheme).',
      );
    }

    if (isReleaseMode && scheme != 'https') {
      throw StateError(
        'API_BASE_URL wajib menggunakan HTTPS pada build rilis (diterima: $normalized).',
      );
    }

    return normalized;
  }
}
