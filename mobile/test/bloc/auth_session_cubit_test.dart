import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';

import '../fixtures/auth_responses.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late _MockAuthRepository repository;
  late _MockTokenStorage tokenStorage;
  late SessionExpiryNotifier expiryNotifier;

  final sampleUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

  setUp(() {
    repository = _MockAuthRepository();
    tokenStorage = _MockTokenStorage();
    expiryNotifier = SessionExpiryNotifier();

    when(() => tokenStorage.sessionEpoch).thenReturn(1);
    when(() => tokenStorage.readAccessToken()).thenAnswer((_) async => null);
    when(() => tokenStorage.readRefreshToken()).thenAnswer((_) async => null);
    when(() => tokenStorage.clearTokens()).thenAnswer((_) async {});
    when(() => repository.logout()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await expiryNotifier.dispose();
  });

  AuthSessionCubit createCubit() {
    return AuthSessionCubit(
      repository: repository,
      tokenStorage: tokenStorage,
      sessionExpiryNotifier: expiryNotifier,
      minSplashDuration: Duration.zero,
    );
  }

  group('AuthSessionCubit (Opsi B — 3 State Ramping)', () {
    test('initial state is AuthSessionBootstrapping with shouldAttachAuth = true', () {
      final cubit = createCubit();
      addTearDown(cubit.close);

      expect(cubit.state, const AuthSessionBootstrapping());
      expect(cubit.shouldAttachAuth, isTrue);
    });

    blocTest<AuthSessionCubit, AuthSessionState>(
      'bootstrap with no stored tokens emits AuthSessionGuest without hitting /auth/me',
      build: createCubit,
      act: (cubit) => cubit.bootstrap(),
      expect: () => const [AuthSessionGuest()],
      verify: (cubit) {
        expect(cubit.shouldAttachAuth, isFalse);
        verifyNever(() => repository.fetchCurrentUser());
      },
    );

    blocTest<AuthSessionCubit, AuthSessionState>(
      'bootstrap with stored token and valid /auth/me emits AuthSessionAuthenticated',
      build: () {
        when(() => tokenStorage.readAccessToken())
            .thenAnswer((_) async => AuthResponseFixtures.accessToken);
        when(() => repository.fetchCurrentUser())
            .thenAnswer((_) async => ApiSuccess<AuthUser>(sampleUser));
        return createCubit();
      },
      act: (cubit) => cubit.bootstrap(),
      expect: () => [AuthSessionAuthenticated(sampleUser)],
      verify: (cubit) {
        expect(cubit.shouldAttachAuth, isTrue);
      },
    );

    blocTest<AuthSessionCubit, AuthSessionState>(
      'bootstrap with AuthFailure (401) clears tokens and emits AuthSessionGuest',
      build: () {
        when(() => tokenStorage.readAccessToken())
            .thenAnswer((_) async => AuthResponseFixtures.accessToken);
        when(() => repository.fetchCurrentUser()).thenAnswer(
          (_) async => const ApiError<AuthUser>(
            AuthFailure(code: 'TOKEN_INVALID', message: 'Token tidak valid.'),
          ),
        );
        return createCubit();
      },
      act: (cubit) => cubit.bootstrap(),
      expect: () => const [AuthSessionGuest()],
      verify: (_) {
        verify(() => tokenStorage.clearTokens()).called(1);
      },
    );

    blocTest<AuthSessionCubit, AuthSessionState>(
      'bootstrap preserves tokens and emits AuthSessionGuest(isOffline: true) on NetworkFailure, 429, or 503 (Opsi B)',
      build: () {
        when(() => tokenStorage.readRefreshToken())
            .thenAnswer((_) async => AuthResponseFixtures.refreshToken);
        when(() => repository.fetchCurrentUser()).thenAnswer(
          (_) async => const ApiError<AuthUser>(
            RateLimitFailure(message: 'Terlalu banyak permintaan.'),
          ),
        );
        return createCubit();
      },
      act: (cubit) => cubit.bootstrap(),
      expect: () => const [AuthSessionGuest(isOffline: true)],
      verify: (cubit) {
        verifyNever(() => tokenStorage.clearTokens());
        expect(cubit.shouldAttachAuth, isFalse);
      },
    );

    blocTest<AuthSessionCubit, AuthSessionState>(
      'retryBootstrap temporarily enables shouldAttachAuth without bouncing to Splash and authenticates on success',
      build: () {
        when(() => repository.fetchCurrentUser())
            .thenAnswer((_) async => ApiSuccess<AuthUser>(sampleUser));
        return createCubit();
      },
      seed: () => const AuthSessionGuest(isOffline: true),
      act: (cubit) => cubit.retryBootstrap(),
      expect: () => [
        const AuthSessionGuest(isOffline: true, isRetryingOffline: true),
        AuthSessionAuthenticated(sampleUser),
      ],
      verify: (cubit) {
        expect(cubit.shouldAttachAuth, isTrue);
      },
    );

    test('SessionExpiryNotifier moves authenticated session to Guest with notice and clearNotice clears it', () async {
      final cubit = createCubit();
      addTearDown(cubit.close);

      cubit.onAuthenticated(sampleUser);
      expect(cubit.state, AuthSessionAuthenticated(sampleUser));

      expiryNotifier.notify('ACCOUNT_INACTIVE', 'Akun Anda dinonaktifkan.');
      await Future<void>.delayed(Duration.zero);

      expect(
        cubit.state,
        const AuthSessionGuest(notice: 'Akun Anda dinonaktifkan.'),
      );

      cubit.clearNotice();
      expect(cubit.state, const AuthSessionGuest());
    });

    blocTest<AuthSessionCubit, AuthSessionState>(
      'logout delegates to repository and emits AuthSessionGuest',
      build: createCubit,
      seed: () => AuthSessionAuthenticated(sampleUser),
      act: (cubit) => cubit.logout(),
      expect: () => const [AuthSessionGuest()],
      verify: (_) {
        verify(() => repository.logout()).called(1);
      },
    );

    test('C3 regression: bootstrap preserves pending expiry notice across minSplashDuration and ignores stale failure after fresh login', () async {
      when(() => tokenStorage.readAccessToken())
          .thenAnswer((_) async => AuthResponseFixtures.accessToken);
      when(() => repository.fetchCurrentUser()).thenAnswer((_) async {
        expiryNotifier.notify('ACCOUNT_INACTIVE', 'Akun dinonaktifkan.');
        return const ApiError<AuthUser>(
          AuthFailure(code: 'ACCOUNT_INACTIVE', message: 'Akun dinonaktifkan.'),
        );
      });

      final cubit = AuthSessionCubit(
        repository: repository,
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: expiryNotifier,
        minSplashDuration: const Duration(milliseconds: 20),
      );
      addTearDown(cubit.close);

      await cubit.bootstrap();
      expect(cubit.state, const AuthSessionGuest(notice: 'Akun dinonaktifkan.'));

      // Fresh login while offline retryBootstrap is pending must NOT be overwritten by stale failure
      cubit.emit(const AuthSessionGuest(isOffline: true));
      final retryCompleter = Completer<ApiResult<AuthUser>>();
      when(() => repository.fetchCurrentUser()).thenAnswer((_) => retryCompleter.future);

      final retryFuture = cubit.retryBootstrap();
      cubit.onAuthenticated(sampleUser);
      retryCompleter.complete(
        const ApiError<AuthUser>(
          AuthFailure(code: 'TOKEN_INVALID', message: 'Stale error'),
        ),
      );
      await retryFuture;

      expect(cubit.state, AuthSessionAuthenticated(sampleUser));
    });

    test('bootstrap recovers to AuthSessionGuest when readAccessToken self-heals PlatformException (epoch bumps)', () async {
      var epoch = 0;
      when(() => tokenStorage.sessionEpoch).thenAnswer((_) => epoch);
      when(() => tokenStorage.readAccessToken()).thenAnswer((_) async {
        epoch++;
        return null;
      });
      when(() => tokenStorage.readRefreshToken()).thenAnswer((_) async => null);

      final cubit = createCubit();
      addTearDown(cubit.close);

      await cubit.bootstrap();
      expect(cubit.state, const AuthSessionGuest());
    });

    test('bootstrap authenticates when readRefreshToken self-heals PlatformException while accessToken is valid', () async {
      var epoch = 0;
      when(() => tokenStorage.sessionEpoch).thenAnswer((_) => epoch);
      when(() => tokenStorage.readAccessToken())
          .thenAnswer((_) async => AuthResponseFixtures.accessToken);
      when(() => tokenStorage.readRefreshToken()).thenAnswer((_) async {
        epoch++;
        return null;
      });
      when(() => repository.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess<AuthUser>(sampleUser));

      final cubit = createCubit();
      addTearDown(cubit.close);

      await cubit.bootstrap();
      expect(cubit.state, AuthSessionAuthenticated(sampleUser));
    });

    blocTest<AuthSessionCubit, AuthSessionState>(
      '4A: bootstrap clears tokens and emits AuthSessionGuest (non-offline) on ForbiddenFailure or ValidationFailure',
      build: () {
        when(() => tokenStorage.readAccessToken())
            .thenAnswer((_) async => AuthResponseFixtures.accessToken);
        when(() => repository.fetchCurrentUser()).thenAnswer(
          (_) async => const ApiError<AuthUser>(
            ForbiddenFailure(message: 'Akses ditolak.'),
          ),
        );
        return createCubit();
      },
      act: (cubit) => cubit.bootstrap(),
      expect: () => const [AuthSessionGuest()],
      verify: (_) {
        verify(() => tokenStorage.clearTokens()).called(1);
      },
    );

    test('retryBootstrap preserves SessionExpiryNotifier notice instead of overwriting it with null', () async {
      when(() => repository.fetchCurrentUser()).thenAnswer((_) async {
        expiryNotifier.notify('ACCOUNT_INACTIVE', 'Akun dinonaktifkan.');
        return const ApiError<AuthUser>(
          AuthFailure(code: 'ACCOUNT_INACTIVE', message: 'Akun dinonaktifkan.'),
        );
      });

      final cubit = createCubit();
      addTearDown(cubit.close);
      cubit.emit(const AuthSessionGuest(isOffline: true));

      await cubit.retryBootstrap();

      expect(cubit.state, const AuthSessionGuest(notice: 'Akun dinonaktifkan.'));
    });

    test('retryBootstrap ignores call when not in offline Guest state', () async {
      final cubit = createCubit();
      addTearDown(cubit.close);

      await cubit.retryBootstrap();
      expect(cubit.state, const AuthSessionBootstrapping());
      verifyNever(() => repository.fetchCurrentUser());
    });
  });
}
