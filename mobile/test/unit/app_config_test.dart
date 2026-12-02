import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('uses default Android emulator base URL without trailing slash', () {
      expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
      expect(AppConfig.apiBaseUrl.endsWith('/'), isFalse);
    });

    test('normalizes single and multiple trailing slashes from configured base URL', () {
      final normalized = AppConfig.validateBaseUrl(
        'http://10.0.2.2:8080/api/v1///',
        isReleaseMode: false,
      );

      expect(normalized, 'http://10.0.2.2:8080/api/v1');
    });

    test('rejects invalid schemes or missing host even in debug mode', () {
      expect(
        () => AppConfig.validateBaseUrl('https://', isReleaseMode: true),
        throwsStateError,
      );
      expect(
        () => AppConfig.validateBaseUrl('ftp://example.com/api', isReleaseMode: false),
        throwsStateError,
      );
      expect(
        () => AppConfig.validateBaseUrl('not-a-url', isReleaseMode: false),
        throwsStateError,
      );
    });

    test('allows cleartext HTTP in debug mode', () {
      expect(
        () => AppConfig.validateBaseUrl(
          'http://10.0.2.2:8080/api/v1',
          isReleaseMode: false,
        ),
        returnsNormally,
      );
    });

    test('fails fast with StateError for cleartext HTTP in release mode', () {
      expect(
        () => AppConfig.validateBaseUrl(
          'http://10.0.2.2:8080/api/v1',
          isReleaseMode: true,
        ),
        throwsStateError,
      );
    });

    test('allows case-insensitive HTTPS URL in release mode', () {
      final url = AppConfig.validateBaseUrl(
        'HTTPS://api.tunasmekarjaya.local/api/v1/',
        isReleaseMode: true,
      );

      expect(url, 'HTTPS://api.tunasmekarjaya.local/api/v1');
    });
  });
}
