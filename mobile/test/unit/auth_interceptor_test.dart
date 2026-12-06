import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/network/auth_interceptor.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';

import '../fixtures/auth_responses.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _accessToken;
  String? _refreshToken;
  int _sessionEpoch = 0;

  @override
  int get sessionEpoch => _sessionEpoch;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _sessionEpoch++;
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
  }

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (expectedEpoch != _sessionEpoch) {
      return false;
    }
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    return true;
  }

  @override
  Future<void> clearTokens() async {
    _sessionEpoch++;
    _accessToken = null;
    _refreshToken = null;
  }
}

typedef _AdapterHandler = Future<ResponseBody> Function(RequestOptions options);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.handler);

  final _AdapterHandler handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  late _InMemoryTokenStorage tokenStorage;
  late SessionExpiryNotifier expiryNotifier;
  late List<SessionExpiredEvent> expiryEvents;
  late StreamSubscription<SessionExpiredEvent> expirySub;

  const initialTokens = AuthTokens(
    accessToken: AuthResponseFixtures.accessToken,
    refreshToken: AuthResponseFixtures.refreshToken,
    tokenType: 'Bearer',
    expiresIn: 900,
  );

  setUp(() async {
    tokenStorage = _InMemoryTokenStorage();
    expiryNotifier = SessionExpiryNotifier();
    expiryEvents = [];
    expirySub = expiryNotifier.stream.listen(expiryEvents.add);
    await tokenStorage.saveTokens(initialTokens);
  });

  tearDown(() async {
    await expirySub.cancel();
    await expiryNotifier.dispose();
  });

  Dio createClient({
    required _AdapterHandler mainHandler,
    required _AdapterHandler refreshHandler,
    bool Function()? shouldAttachAuth,
    String baseUrl = 'http://localhost:8080/api/v1',
  }) {
    final baseOptions = BaseOptions(baseUrl: baseUrl);
    final refreshDio = Dio(baseOptions)
      ..httpClientAdapter = _FakeHttpClientAdapter(refreshHandler);
    final dio = Dio(baseOptions)
      ..httpClientAdapter = _FakeHttpClientAdapter(mainHandler);
    dio.interceptors.add(
      AuthInterceptor(
        dio: dio,
        refreshDio: refreshDio,
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: expiryNotifier,
        shouldAttachAuth: shouldAttachAuth ?? () => true,
      ),
    );
    return dio;
  }

  group('AuthInterceptor', () {
    test('bypasses Authorization header & refresh for public routes, subpath deployments, external origins, and skipAuth', () async {
      final seenAuthHeaders = <String?>[];
      var refreshCalls = 0;

      final dio = createClient(
        baseUrl: 'https://campus.example.edu/toko-bunga/api/v1',
        mainHandler: (options) async {
          seenAuthHeaders.add(options.headers['Authorization'] as String?);
          if (options.path.contains('login')) {
            return _jsonBody(AuthResponseFixtures.error401InvalidCredentialsJson, 401);
          }
          return _jsonBody({'status': 'success', 'data': null}, 200);
        },
        refreshHandler: (_) async {
          refreshCalls++;
          return _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200);
        },
      );

      await dio.get<dynamic>('/health');
      await dio.get<dynamic>('/health/');
      await dio.post<dynamic>('/auth/register');
      await dio.post<dynamic>('/auth/forgot-password/');
      await dio.post<dynamic>('/auth/reset-password');
      await dio.get<dynamic>('/custom', options: Options(extra: {'skipAuth': true}));
      // External origin must NEVER receive Bearer JWT (C4)
      await dio.get<dynamic>('https://cdn.other-domain.com/image.png');

      await expectLater(
        dio.post<dynamic>('/auth/login'),
        throwsA(isA<DioException>()),
      );

      expect(seenAuthHeaders.every((h) => h == null), isTrue);
      expect(refreshCalls, 0);
      expect(expiryEvents, isEmpty);
      expect(await tokenStorage.readAccessToken(), AuthResponseFixtures.accessToken);
    });

    test('does not attach dormant token or refresh when shouldAttachAuth() is false (Guest mode)', () async {
      String? sentAuth;
      var refreshCalls = 0;

      final dio = createClient(
        shouldAttachAuth: () => false,
        mainHandler: (options) async {
          sentAuth = options.headers['Authorization'] as String?;
          return _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401);
        },
        refreshHandler: (_) async {
          refreshCalls++;
          return _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200);
        },
      );

      await expectLater(
        dio.get<dynamic>('/auth/me'),
        throwsA(isA<DioException>()),
      );

      expect(sentAuth, isNull);
      expect(refreshCalls, 0);
      expect(expiryEvents, isEmpty);
      expect(await tokenStorage.readAccessToken(), AuthResponseFixtures.accessToken);
    });

    test('single-flight lock: 3 concurrent 401 TOKEN_EXPIRED requests trigger exactly 1 refresh and all retry 200', () async {
      var refreshCalls = 0;
      final refreshStarted = Completer<void>();
      final refreshCompleter = Completer<ResponseBody>();

      final dio = createClient(
        mainHandler: (options) async {
          final auth = options.headers['Authorization'] as String?;
          if (auth == 'Bearer ${AuthResponseFixtures.refreshedAccessToken}') {
            return _jsonBody(AuthResponseFixtures.meSuccess200Json, 200);
          }
          return _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401);
        },
        refreshHandler: (_) {
          refreshCalls++;
          if (!refreshStarted.isCompleted) {
            refreshStarted.complete();
          }
          return refreshCompleter.future;
        },
      );

      final futures = [
        dio.get<dynamic>('/auth/me'),
        dio.get<dynamic>('/orders'),
        dio.get<dynamic>('/favorites'),
      ];

      await refreshStarted.future;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(refreshCalls, 1);

      refreshCompleter.complete(_jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200));

      final responses = await Future.wait(futures);
      expect(responses.every((r) => r.statusCode == 200), isTrue);
      expect(refreshCalls, 1);
      expect(await tokenStorage.readAccessToken(), AuthResponseFixtures.refreshedAccessToken);
      expect(await tokenStorage.readRefreshToken(), AuthResponseFixtures.rotatedRefreshToken);
      expect(expiryEvents, isEmpty);
    });

    test('C1 regression: late parallel 401 arriving AFTER single-flight refresh retries directly via public API without double-refresh', () async {
      var refreshCalls = 0;
      final lateRequestCompleter = Completer<ResponseBody>();

      final dio = createClient(
        mainHandler: (options) async {
          final auth = options.headers['Authorization'] as String?;
          if (auth == 'Bearer ${AuthResponseFixtures.refreshedAccessToken}') {
            return _jsonBody(AuthResponseFixtures.meSuccess200Json, 200);
          }
          if (options.path == '/slow-orders') {
            return lateRequestCompleter.future;
          }
          return _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401);
        },
        refreshHandler: (_) async {
          refreshCalls++;
          return _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200);
        },
      );

      // Start slow request first with old token, then fast request triggers refresh and completes
      final slowFuture = dio.get<dynamic>('/slow-orders');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final fastResponse = await dio.get<dynamic>('/auth/me');
      expect(fastResponse.statusCode, 200);
      expect(refreshCalls, 1);

      // Now slow request finally fails 401 TOKEN_EXPIRED AFTER refresh already finished!
      lateRequestCompleter.complete(_jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401));
      final slowResponse = await slowFuture;

      expect(slowResponse.statusCode, 200);
      expect(refreshCalls, 1); // Must NOT call /auth/refresh a second time!
    });

    test('C2 regression: refresh-only storage (null accessToken) proactively refreshes in onRequest and succeeds 200', () async {
      var refreshCalls = 0;
      tokenStorage._accessToken = null;

      final dio = createClient(
        mainHandler: (options) async {
          final auth = options.headers['Authorization'] as String?;
          if (auth == 'Bearer ${AuthResponseFixtures.refreshedAccessToken}') {
            return _jsonBody(AuthResponseFixtures.meSuccess200Json, 200);
          }
          return _jsonBody(AuthResponseFixtures.error401UnauthorizedJson, 401);
        },
        refreshHandler: (_) async {
          refreshCalls++;
          return _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200);
        },
      );

      final response = await dio.get<dynamic>('/auth/me');
      expect(response.statusCode, 200);
      expect(refreshCalls, 1);
      expect(await tokenStorage.readAccessToken(), AuthResponseFixtures.refreshedAccessToken);
    });

    test('sessionEpoch guard: stale 401 TOKEN_INVALID after changePassword saveTokens does NOT wipe new session', () async {
      final staleRequestCompleter = Completer<ResponseBody>();

      final dio = createClient(
        mainHandler: (_) => staleRequestCompleter.future,
        refreshHandler: (_) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
      );

      final pendingRequest = dio.get<dynamic>('/orders');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      const newSessionTokens = AuthTokens(
        accessToken: 'new_after_change_password',
        refreshToken: 'new_refresh_after_change_password',
        tokenType: 'Bearer',
        expiresIn: 900,
      );
      await tokenStorage.saveTokens(newSessionTokens);

      staleRequestCompleter.complete(
        _jsonBody(AuthResponseFixtures.error401TokenInvalidJson, 401),
      );

      await expectLater(pendingRequest, throwsA(isA<DioException>()));
      expect(await tokenStorage.readAccessToken(), 'new_after_change_password');
      expect(await tokenStorage.readRefreshToken(), 'new_refresh_after_change_password');
      expect(expiryEvents, isEmpty);
    });

    test('sessionEpoch guard: in-flight refresh for User A finishing after User B login does NOT overwrite User B tokens', () async {
      final refreshCompleter = Completer<ResponseBody>();

      final dio = createClient(
        mainHandler: (_) async => _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401),
        refreshHandler: (_) => refreshCompleter.future,
      );

      final userARequest = dio.get<dynamic>('/auth/me');
      await Future<void>.delayed(const Duration(milliseconds: 15));

      const userBTokens = AuthTokens(
        accessToken: 'user_b_access',
        refreshToken: 'user_b_refresh',
        tokenType: 'Bearer',
        expiresIn: 900,
      );
      await tokenStorage.saveTokens(userBTokens);

      refreshCompleter.complete(_jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200));

      await expectLater(userARequest, throwsA(isA<DioException>()));
      expect(await tokenStorage.readAccessToken(), 'user_b_access');
      expect(await tokenStorage.readRefreshToken(), 'user_b_refresh');
      expect(expiryEvents, isEmpty);
    });

    test('clears tokens & notifies expiry immediately without hitting /auth/refresh when refreshToken is null', () async {
      var refreshCalls = 0;
      tokenStorage._refreshToken = null;

      final dio = createClient(
        mainHandler: (_) async => _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401),
        refreshHandler: (_) async {
          refreshCalls++;
          return _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200);
        },
      );

      await expectLater(dio.get<dynamic>('/auth/me'), throwsA(isA<DioException>()));

      expect(refreshCalls, 0);
      expect(await tokenStorage.readAccessToken(), isNull);
      expect(expiryEvents, hasLength(1));
      expect(expiryEvents.first.code, 'TOKEN_EXPIRED');
    });

    test('preserves tokens when /auth/refresh fails with network error', () async {
      final dio = createClient(
        mainHandler: (_) async => _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401),
        refreshHandler: (options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        },
      );

      await expectLater(dio.get<dynamic>('/auth/me'), throwsA(isA<DioException>()));

      expect(await tokenStorage.readAccessToken(), AuthResponseFixtures.accessToken);
      expect(await tokenStorage.readRefreshToken(), AuthResponseFixtures.refreshToken);
      expect(expiryEvents, isEmpty);
    });

    test('clears tokens and emits SessionExpiredEvent on terminal 401 codes (unless skipSessionExpiryNotify)', () async {
      for (final entry in [
        (AuthResponseFixtures.error401AccountInactiveJson, 'ACCOUNT_INACTIVE'),
        (AuthResponseFixtures.error401TokenInvalidJson, 'TOKEN_INVALID'),
        (AuthResponseFixtures.error401RefreshReusedJson, 'REFRESH_TOKEN_REUSED'),
        (AuthResponseFixtures.error401UnauthorizedJson, 'UNAUTHORIZED'),
      ]) {
        expiryEvents.clear();
        await tokenStorage.saveTokens(initialTokens);

        final dio = createClient(
          mainHandler: (_) async => _jsonBody(entry.$1, 401),
          refreshHandler: (_) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
        );

        await expectLater(
          dio.get<dynamic>('/auth/me'),
          throwsA(isA<DioException>()),
        );

        expect(await tokenStorage.readAccessToken(), isNull);
        expect(await tokenStorage.readRefreshToken(), isNull);
        expect(expiryEvents, hasLength(1));
        expect(expiryEvents.first.code, entry.$2);
      }

      // Verify skipSessionExpiryNotify suppresses false snackbar during intentional logout (C3)
      expiryEvents.clear();
      await tokenStorage.saveTokens(initialTokens);
      final dio = createClient(
        mainHandler: (_) async => _jsonBody(AuthResponseFixtures.error401TokenInvalidJson, 401),
        refreshHandler: (_) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
      );
      await expectLater(
        dio.post<dynamic>(
          '/auth/logout',
          options: Options(extra: {'skipAuthRefresh': true, 'skipSessionExpiryNotify': true}),
        ),
        throwsA(isA<DioException>()),
      );
      expect(expiryEvents, isEmpty);
    });

    test('4A: clears tokens and notifies expiry when /auth/refresh returns 422 VALIDATION_ERROR', () async {
      final dio = createClient(
        mainHandler: (_) async => _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401),
        refreshHandler: (_) async => _jsonBody({
          'status': 'error',
          'code': 'VALIDATION_ERROR',
          'message': 'Refresh token tidak valid.',
          'errors': {'refresh_token': 'Minimal 32 karakter.'},
        }, 422),
      );

      await expectLater(dio.get<dynamic>('/auth/me'), throwsA(isA<DioException>()));

      expect(await tokenStorage.readAccessToken(), isNull);
      expect(await tokenStorage.readRefreshToken(), isNull);
      expect(expiryEvents, hasLength(1));
      expect(expiryEvents.first.code, 'VALIDATION_ERROR');
    });

    test('does not attach Bearer token to absolute external URLs when baseUrl is empty', () async {
      final seenAuthHeaders = <String?>[];
      final dio = createClient(
        baseUrl: '',
        mainHandler: (options) async {
          seenAuthHeaders.add(options.headers['Authorization'] as String?);
          return _jsonBody({'status': 'success', 'data': null}, 200);
        },
        refreshHandler: (_) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
      );

      await dio.get<dynamic>('https://evil.example.com/steal');
      await dio.get<dynamic>('/orders');

      expect(seenAuthHeaders, [
        isNull,
        'Bearer ${AuthResponseFixtures.accessToken}',
      ]);
    });

    test('_isPublicBypass enforces path segment boundary on basePath', () async {
      final seenAuthHeaders = <String?>[];
      final dio = createClient(
        baseUrl: 'https://campus.example.edu/toko',
        mainHandler: (options) async {
          seenAuthHeaders.add(options.headers['Authorization'] as String?);
          return _jsonBody({'status': 'success', 'data': null}, 200);
        },
        refreshHandler: (_) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
      );

      // /toko/health IS public bypass
      await dio.get<dynamic>('https://campus.example.edu/toko/health');
      // /toko-admin/health is NOT under /toko/ subpath and must receive Bearer
      await dio.get<dynamic>('https://campus.example.edu/toko-admin/health');

      expect(seenAuthHeaders, [
        isNull,
        'Bearer ${AuthResponseFixtures.accessToken}',
      ]);
    });
  });
}
