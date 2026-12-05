import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockFlutterSecureStorage rawStorage;
  late SecureTokenStorage tokenStorage;

  const sampleTokens = AuthTokens(
    accessToken: 'acc_1',
    refreshToken: 'ref_1',
    tokenType: 'Bearer',
    expiresIn: 900,
  );

  const rotatedTokens = AuthTokens(
    accessToken: 'acc_2',
    refreshToken: 'ref_2',
    tokenType: 'Bearer',
    expiresIn: 900,
  );

  setUp(() {
    rawStorage = _MockFlutterSecureStorage();
    tokenStorage = SecureTokenStorage(storage: rawStorage);

    when(() => rawStorage.deleteAll()).thenAnswer((_) async {});
    when(() => rawStorage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
    when(
      () => rawStorage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((_) async {});
  });

  group('SecureTokenStorage (Self-Healing + Synchronous sessionEpoch)', () {
    test('saveTokens increments sessionEpoch synchronously BEFORE await finishes', () async {
      final writeCompleter = Completer<void>();
      when(
        () => rawStorage.write(
          key: SecureTokenStorage.accessTokenKey,
          value: 'acc_1',
        ),
      ).thenAnswer((_) => writeCompleter.future);

      expect(tokenStorage.sessionEpoch, 0);
      final saveFuture = tokenStorage.saveTokens(sampleTokens);
      expect(tokenStorage.sessionEpoch, 1);

      writeCompleter.complete();
      await saveFuture;
      expect(tokenStorage.sessionEpoch, 1);
    });

    test('saveRefreshedTokens preserves sessionEpoch on match and aborts on stale epoch', () async {
      await tokenStorage.saveTokens(sampleTokens);
      final epoch = tokenStorage.sessionEpoch;

      final saved = await tokenStorage.saveRefreshedTokens(
        rotatedTokens,
        expectedEpoch: epoch,
      );
      expect(saved, isTrue);
      expect(tokenStorage.sessionEpoch, epoch);

      final staleSaved = await tokenStorage.saveRefreshedTokens(
        sampleTokens,
        expectedEpoch: epoch - 1,
      );
      expect(staleSaved, isFalse);
    });

    test('clearTokens deletes only auth keys without calling deleteAll on normal logout', () async {
      await tokenStorage.clearTokens();

      verify(() => rawStorage.delete(key: SecureTokenStorage.accessTokenKey)).called(1);
      verify(() => rawStorage.delete(key: SecureTokenStorage.refreshTokenKey)).called(1);
      verifyNever(() => rawStorage.deleteAll());
    });

    test('self-heals PlatformException on read, saveTokens, and clearTokens', () async {
      // Read PlatformException -> deleteAll + bump epoch + returns null
      when(() => rawStorage.read(key: SecureTokenStorage.accessTokenKey))
          .thenThrow(PlatformException(code: 'KEYSTORE_CORRUPT'));

      final value = await tokenStorage.readAccessToken();
      expect(value, isNull);
      expect(tokenStorage.sessionEpoch, 1);
      verify(() => rawStorage.deleteAll()).called(1);

      // saveTokens PlatformException -> deleteAll + retry write 1x
      var writeAttempts = 0;
      when(
        () => rawStorage.write(
          key: SecureTokenStorage.accessTokenKey,
          value: 'acc_1',
        ),
      ).thenAnswer((_) async {
        writeAttempts++;
        if (writeAttempts == 1) {
          throw PlatformException(code: 'KEYSTORE_CORRUPT');
        }
      });

      await tokenStorage.saveTokens(sampleTokens);
      expect(writeAttempts, 2);
      verify(() => rawStorage.deleteAll()).called(1);

      // clearTokens PlatformException -> falls back to deleteAll cleanly
      when(() => rawStorage.delete(key: SecureTokenStorage.accessTokenKey))
          .thenThrow(PlatformException(code: 'KEYSTORE_CORRUPT'));

      await expectLater(tokenStorage.clearTokens(), completes);
      verify(() => rawStorage.deleteAll()).called(1);
    });

    test('clearTokens aborts remaining deletes when saveTokens advances sessionEpoch mid-flight', () async {
      final deleteAccessCompleter = Completer<void>();
      when(() => rawStorage.delete(key: SecureTokenStorage.accessTokenKey))
          .thenAnswer((_) => deleteAccessCompleter.future);

      final clearFuture = tokenStorage.clearTokens();
      expect(tokenStorage.sessionEpoch, 1);

      // New login occurs while clearTokens is suspended on delete(accessTokenKey)
      await tokenStorage.saveTokens(sampleTokens);
      expect(tokenStorage.sessionEpoch, 2);

      deleteAccessCompleter.completeError(PlatformException(code: 'KEYSTORE_STALE'));
      await clearFuture;

      verifyNever(() => rawStorage.delete(key: SecureTokenStorage.refreshTokenKey));
      verifyNever(() => rawStorage.deleteAll());
    });

    test('saveRefreshedTokens aborts writing refreshTokenKey when saveTokens advances sessionEpoch mid-write', () async {
      await tokenStorage.saveTokens(sampleTokens);
      final staleEpoch = tokenStorage.sessionEpoch;

      final writeAccessCompleter = Completer<void>();
      when(
        () => rawStorage.write(
          key: SecureTokenStorage.accessTokenKey,
          value: rotatedTokens.accessToken,
        ),
      ).thenAnswer((_) => writeAccessCompleter.future);

      final refreshFuture = tokenStorage.saveRefreshedTokens(
        rotatedTokens,
        expectedEpoch: staleEpoch,
      );

      // New login advances epoch while refreshed accessToken write is in flight
      await tokenStorage.saveTokens(sampleTokens);
      writeAccessCompleter.complete();

      final saved = await refreshFuture;
      expect(saved, isFalse);
      verifyNever(
        () => rawStorage.write(
          key: SecureTokenStorage.refreshTokenKey,
          value: rotatedTokens.refreshToken,
        ),
      );
    });
  });
}
