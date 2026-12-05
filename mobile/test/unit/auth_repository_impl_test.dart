import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_tokens_model.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_session_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

import '../fixtures/auth_responses.dart';

class _MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class _MockTokenStorage extends Mock implements TokenStorage {}

class _FakeAuthTokens extends Fake implements AuthTokens {}

void main() {
  late _MockAuthRemoteDataSource dataSource;
  late _MockTokenStorage tokenStorage;
  late AuthRepositoryImpl repository;

  final sampleUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);
  final sampleTokens = AuthTokensModel.fromJson(AuthResponseFixtures.tokenPairJson);
  final rotatedTokens = AuthTokensModel.fromJson(AuthResponseFixtures.rotatedTokenPairJson);

  setUpAll(() {
    registerFallbackValue(_FakeAuthTokens());
  });

  setUp(() {
    dataSource = _MockAuthRemoteDataSource();
    tokenStorage = _MockTokenStorage();
    repository = AuthRepositoryImpl(
      remoteDataSource: dataSource,
      tokenStorage: tokenStorage,
    );

    when(() => tokenStorage.saveTokens(any())).thenAnswer((_) async {});
    when(() => tokenStorage.clearTokens()).thenAnswer((_) async {});
  });

  group('AuthRepositoryImpl', () {
    test('register sends 3 fields (name, email, password — no phone), saves tokens, and returns user', () async {
      when(
        () => dataSource.register(
          name: 'Dewi Anggrek',
          email: 'dewi.anggrek@example.com',
          password: 'MekarIndah#2026',
        ),
      ).thenAnswer((_) async => AuthSessionResult(user: sampleUser, tokens: sampleTokens));

      final result = await repository.register(
        name: 'Dewi Anggrek',
        email: 'dewi.anggrek@example.com',
        password: 'MekarIndah#2026',
      );

      expect(result, ApiSuccess<AuthUser>(sampleUser));
      verify(() => tokenStorage.saveTokens(sampleTokens)).called(1);
    });

    test('login saves tokens and returns ApiSuccess<AuthUser>', () async {
      when(
        () => dataSource.login(
          email: 'dewi.anggrek@example.com',
          password: 'MekarIndah#2026',
        ),
      ).thenAnswer((_) async => AuthSessionResult(user: sampleUser, tokens: sampleTokens));

      final result = await repository.login(
        email: 'dewi.anggrek@example.com',
        password: 'MekarIndah#2026',
      );

      expect(result, ApiSuccess<AuthUser>(sampleUser));
      verify(() => tokenStorage.saveTokens(sampleTokens)).called(1);
    });

    test('changePassword (4A) overwrites stored tokens immediately with new token pair', () async {
      when(
        () => dataSource.changePassword(
          currentPassword: 'MekarIndah#2026',
          newPassword: 'SandiBaru#2026',
        ),
      ).thenAnswer((_) async => rotatedTokens);

      final result = await repository.changePassword(
        currentPassword: 'MekarIndah#2026',
        newPassword: 'SandiBaru#2026',
      );

      expect(result, const ApiSuccess<void>(null));
      verify(() => tokenStorage.saveTokens(rotatedTokens)).called(1);
    });

    test('logout (A2) revokes refresh token once when JWT is active and clears local storage', () async {
      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).thenAnswer((_) async {});

      await repository.logout();

      verify(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).called(1);
      verifyNever(() => dataSource.refreshTokens(any()));
      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('logout (A2 — Explicit Refresh-Then-Logout) refreshes once on 401 TOKEN_EXPIRED then revokes NEW refresh token', () async {
      final requestOptions = RequestOptions(path: '/auth/logout');
      final expired401 = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 401,
          data: AuthResponseFixtures.error401TokenExpiredJson,
        ),
      );

      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).thenThrow(expired401);
      when(() => dataSource.refreshTokens(AuthResponseFixtures.refreshToken))
          .thenAnswer((_) async => AuthSessionResult(user: sampleUser, tokens: rotatedTokens));
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.rotatedRefreshToken,
          overrideAccessToken: AuthResponseFixtures.refreshedAccessToken,
        ),
      ).thenAnswer((_) async {});

      await repository.logout();

      verify(() => dataSource.refreshTokens(AuthResponseFixtures.refreshToken)).called(1);
      verify(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.rotatedRefreshToken,
          overrideAccessToken: AuthResponseFixtures.refreshedAccessToken,
        ),
      ).called(1);
      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('logout (A2) refreshes and revokes NEW refresh token when accessToken is missing (401 UNAUTHORIZED)', () async {
      final requestOptions = RequestOptions(path: '/auth/logout');
      final unauthorized401 = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 401,
          data: AuthResponseFixtures.error401UnauthorizedJson,
        ),
      );

      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).thenThrow(unauthorized401);
      when(() => dataSource.refreshTokens(AuthResponseFixtures.refreshToken))
          .thenAnswer((_) async => AuthSessionResult(user: sampleUser, tokens: rotatedTokens));
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.rotatedRefreshToken,
          overrideAccessToken: AuthResponseFixtures.refreshedAccessToken,
        ),
      ).thenAnswer((_) async {});

      await repository.logout();

      verify(() => dataSource.refreshTokens(AuthResponseFixtures.refreshToken)).called(1);
      verify(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.rotatedRefreshToken,
          overrideAccessToken: AuthResponseFixtures.refreshedAccessToken,
        ),
      ).called(1);
      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('logout always clears local storage in finally even when offline', () async {
      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/auth/logout'),
          type: DioExceptionType.connectionError,
        ),
      );

      await repository.logout();

      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('C3 regression: concurrent double-tap logout triggers refresh/logout only ONCE (anti Strict Reuse Detection)', () async {
      final logoutCompleter = Completer<void>();
      when(() => tokenStorage.readRefreshToken())
          .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
      when(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).thenAnswer((_) => logoutCompleter.future);

      final call1 = repository.logout();
      final call2 = repository.logout();

      await Future<void>.delayed(const Duration(milliseconds: 10));
      logoutCompleter.complete();
      await Future.wait([call1, call2]);

      verify(
        () => dataSource.logout(
          refreshToken: AuthResponseFixtures.refreshToken,
          overrideAccessToken: null,
        ),
      ).called(1);
      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('forgotPassword maps 503 SMTP error to ServerFailure', () async {
      final requestOptions = RequestOptions(path: '/auth/forgot-password');
      when(() => dataSource.forgotPassword(email: 'dewi.anggrek@example.com')).thenThrow(
        DioException(
          requestOptions: requestOptions,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: requestOptions,
            statusCode: 503,
            data: AuthResponseFixtures.error503SmtpUnavailableJson,
          ),
        ),
      );

      final result = await repository.forgotPassword(email: 'dewi.anggrek@example.com');

      expect(result, isA<ApiError<void>>());
      final failure = (result as ApiError<void>).failure;
      expect(failure, isA<ServerFailure>());
      expect(failure.statusCode, 503);
      expect(failure.code, 'SERVICE_UNAVAILABLE');
    });
  });
}
