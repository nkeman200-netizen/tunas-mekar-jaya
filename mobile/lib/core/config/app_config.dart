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

  /// Menyambungkan path relatif media (`/uploads/...`) ke origin host [baseUrl]
  /// tanpa menyisipkan segmen `/api/v1`, serta menolak skema selain `http`/`https` atau `//`.
  static String? resolveMediaUrl(String? rawUrl, {String? baseUrl}) {
    if (rawUrl == null) {
      return null;
    }
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.startsWith('//') || trimmed.contains(r'\')) {
      return null;
    }

    if (trimmed.startsWith('/')) {
      final baseUri = Uri.tryParse(baseUrl ?? apiBaseUrl);
      if (baseUri == null || !baseUri.hasAuthority || baseUri.host.isEmpty) {
        return null;
      }
      final scheme = baseUri.scheme.toLowerCase();
      if (scheme != 'http' && scheme != 'https') {
        return null;
      }
      return baseUri.resolve(trimmed).toString();
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        !parsed.hasScheme ||
        !parsed.hasAuthority ||
        parsed.host.isEmpty) {
      return null;
    }
    final scheme = parsed.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return null;
    }
    return parsed.toString();
  }
}
