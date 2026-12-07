import 'dart:async';

import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_tokens_model.dart';

/// Interceptor Dio untuk menyisipkan JWT Bearer & auto-refresh single-flight (1A).
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._dio,
    required this._refreshDio,
    required this._tokenStorage,
    required this._sessionExpiryNotifier,
    required this._shouldAttachAuth,
  });

  static const Set<String> _publicPaths = {
    '/health',
    '/store/help',
    '/auth/register',
    '/auth/login',
    '/auth/refresh',
    '/auth/forgot-password',
    '/auth/reset-password',
  };

  static const Set<String> _terminal401Codes = {
    'ACCOUNT_INACTIVE',
    'TOKEN_INVALID',
    'REFRESH_TOKEN_REUSED',
    'REFRESH_TOKEN_INVALID',
    'UNAUTHORIZED',
  };

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStorage _tokenStorage;
  final SessionExpiryNotifier _sessionExpiryNotifier;
  final bool Function() _shouldAttachAuth;

  Completer<bool>? _activeRefresh;
  int? _activeRefreshEpoch;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Request hasil retry sudah membawa Bearer & epoch yang dipin secara eksplisit (W3).
    if (options.extra['retried'] == true) {
      handler.next(options);
      return;
    }

    if (!_isSameOrigin(options) || _isPublicBypass(options) || !_shouldAttachAuth()) {
      handler.next(options);
      return;
    }

    final requestEpoch = _tokenStorage.sessionEpoch;
    // Selalu catat requestEpoch bahkan saat accessToken null (C2).
    options.extra['requestEpoch'] = requestEpoch;

    var accessToken = await _tokenStorage.readAccessToken();

    // Jika accessToken kosong namun refreshToken tersedia (mis. bootstrap refresh-only),
    // lakukan single-flight refresh proaktif sebelum menembak endpoint terproteksi (C2).
    if (accessToken == null || accessToken.isEmpty) {
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken != null &&
          refreshToken.isNotEmpty &&
          options.extra['skipAuthRefresh'] != true &&
          _tokenStorage.sessionEpoch == requestEpoch) {
        final refreshed = await _runSingleFlightRefresh(requestEpoch);
        if (refreshed && _tokenStorage.sessionEpoch == requestEpoch) {
          accessToken = await _tokenStorage.readAccessToken();
        }
      }
    }

    if (accessToken != null &&
        accessToken.isNotEmpty &&
        _tokenStorage.sessionEpoch == requestEpoch) {
      options.headers['Authorization'] = 'Bearer $accessToken';
      options.extra['sentAccessToken'] = accessToken;
    }

    if (options.data is FormData) {
      // Snapshot FormData sebelum Dio mem-finalisasi stream multipart saat request pertama dikirim.
      options.extra['_retryFormDataClone'] = (options.data as FormData).clone();
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;

    if (!_isSameOrigin(options) || _isPublicBypass(options) || !_shouldAttachAuth()) {
      handler.next(err);
      return;
    }

    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }

    final errorCode = _extractCode(err.response?.data);
    final errorMessage = _extractMessage(err.response?.data);
    final requestEpoch = options.extra['requestEpoch'] as int?;
    final sentAccessToken = options.extra['sentAccessToken'] as String?;
    final alreadyRetried = options.extra['retried'] == true;
    final skipAuthRefresh = options.extra['skipAuthRefresh'] == true;
    final skipNotify = options.extra['skipSessionExpiryNotify'] == true;

    // Guard sessionEpoch: sesi sudah berubah (changePassword/login baru/logout) -> abaikan error basi!
    if (requestEpoch == null || _tokenStorage.sessionEpoch != requestEpoch) {
      handler.next(err);
      return;
    }

    // Jika request awal tidak mengirim Bearer token sama sekali, jangan hapus sesi aktif (C2).
    if (sentAccessToken == null || sentAccessToken.isEmpty) {
      handler.next(err);
      return;
    }

    if (errorCode == 'TOKEN_EXPIRED' && !alreadyRetried && !skipAuthRefresh) {
      // 1. Jika accessToken pada sesi YANG SAMA sudah dirotasi request lain, langsung retry 1x.
      final currentAccessToken = await _tokenStorage.readAccessToken();
      if (_tokenStorage.sessionEpoch != requestEpoch) {
        handler.next(err);
        return;
      }
      if (currentAccessToken != null &&
          currentAccessToken.isNotEmpty &&
          currentAccessToken != sentAccessToken) {
        return _retryWithToken(options, currentAccessToken, requestEpoch, handler, err);
      }

      // 2. Pastikan refresh token tersedia sebelum memanggil jaringan.
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _clearAndNotifyIfSameEpoch(
          requestEpoch,
          'TOKEN_EXPIRED',
          errorMessage ?? 'Sesi Anda telah berakhir. Silakan masuk kembali.',
          skipNotify: skipNotify,
        );
        handler.next(err);
        return;
      }

      // 3. Single-flight lock refresh per-epoch (C1).
      final refreshed = await _runSingleFlightRefresh(requestEpoch);
      if (refreshed && _tokenStorage.sessionEpoch == requestEpoch) {
        final freshAccessToken = await _tokenStorage.readAccessToken();
        if (_tokenStorage.sessionEpoch == requestEpoch &&
            freshAccessToken != null &&
            freshAccessToken.isNotEmpty) {
          return _retryWithToken(options, freshAccessToken, requestEpoch, handler, err);
        }
      }

      handler.next(err);
      return;
    }

    if (_terminal401Codes.contains(errorCode) ||
        (errorCode == 'TOKEN_EXPIRED' && alreadyRetried)) {
      await _clearAndNotifyIfSameEpoch(
        requestEpoch,
        errorCode ?? 'UNAUTHORIZED',
        errorMessage ?? 'Sesi Anda telah berakhir. Silakan masuk kembali.',
        skipNotify: skipNotify,
      );
    }

    handler.next(err);
  }

  Future<bool> _runSingleFlightRefresh(int requestEpoch) async {
    final existing = _activeRefresh;
    if (existing != null && _activeRefreshEpoch == requestEpoch) {
      return existing.future;
    }

    final completer = Completer<bool>();
    _activeRefresh = completer;
    _activeRefreshEpoch = requestEpoch;

    try {
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _clearAndNotifyIfSameEpoch(
          requestEpoch,
          'TOKEN_EXPIRED',
          'Sesi Anda telah berakhir. Silakan masuk kembali.',
        );
        completer.complete(false);
        return false;
      }

      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final data = response.data?['data'];
      if (data is! Map<String, dynamic>) {
        completer.complete(false);
        return false;
      }

      final newTokens = AuthTokensModel.fromJson(data);

      // Simpan dalam sesi yang sama tanpa menaikkan sessionEpoch; tolak jika epoch sudah berubah!
      final saved = await _tokenStorage.saveRefreshedTokens(
        newTokens,
        expectedEpoch: requestEpoch,
      );
      completer.complete(saved);
      return saved;
    } on DioException catch (refreshErr) {
      final statusCode = refreshErr.response?.statusCode;
      if (statusCode == 401 || statusCode == 422) {
        final defaultCode =
            statusCode == 422 ? 'VALIDATION_ERROR' : 'REFRESH_TOKEN_INVALID';
        final code = _extractCode(refreshErr.response?.data) ?? defaultCode;
        final message = _extractMessage(refreshErr.response?.data) ??
            'Sesi Anda telah berakhir. Silakan masuk kembali.';
        await _clearAndNotifyIfSameEpoch(requestEpoch, code, message);
      }
      // Network/5xx error: jangan hapus token agar sesi tetap aman saat offline.
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      if (identical(_activeRefresh, completer)) {
        _activeRefresh = null;
        _activeRefreshEpoch = null;
      }
    }
  }

  Future<void> _retryWithToken(
    RequestOptions options,
    String accessToken,
    int requestEpoch,
    ErrorInterceptorHandler handler,
    DioException originalError,
  ) async {
    try {
      final retryHeaders = Map<String, dynamic>.from(options.headers)
        ..['Authorization'] = 'Bearer $accessToken';
      final retryExtra = Map<String, dynamic>.from(options.extra)
        ..remove('_retryFormDataClone')
        ..['retried'] = true
        ..['requestEpoch'] = requestEpoch
        ..['sentAccessToken'] = accessToken;

      final retryClone = options.extra['_retryFormDataClone'];
      final retryData = retryClone is FormData
          ? retryClone
          : (options.data is FormData
              ? (options.data as FormData).clone()
              : options.data);

      final response = await _dio.request<dynamic>(
        options.path,
        data: retryData,
        queryParameters: options.queryParameters,
        cancelToken: options.cancelToken,
        onSendProgress: options.onSendProgress,
        onReceiveProgress: options.onReceiveProgress,
        options: Options(
          method: options.method,
          headers: retryHeaders,
          responseType: options.responseType,
          contentType: options.contentType,
          validateStatus: options.validateStatus,
          receiveDataWhenStatusError: options.receiveDataWhenStatusError,
          followRedirects: options.followRedirects,
          extra: retryExtra,
        ),
      );
      handler.resolve(response);
    } on DioException catch (retryErr) {
      handler.reject(retryErr);
    } catch (_) {
      handler.reject(originalError);
    }
  }

  Future<void> _clearAndNotifyIfSameEpoch(
    int requestEpoch,
    String code,
    String message, {
    bool skipNotify = false,
  }) async {
    if (_tokenStorage.sessionEpoch != requestEpoch) {
      return;
    }
    await _tokenStorage.clearTokens();
    if (!skipNotify) {
      _sessionExpiryNotifier.notify(code, message);
    }
  }

  bool _isSameOrigin(RequestOptions options) {
    final baseUri = Uri.tryParse(_dio.options.baseUrl);
    final reqUri = options.uri;
    if (baseUri == null || !baseUri.hasScheme || baseUri.host.isEmpty) {
      // Jika baseUrl kosong, hanya izinkan path relatif agar Bearer tidak bocor ke URL absolut.
      return !reqUri.hasScheme && reqUri.host.isEmpty;
    }
    return reqUri.scheme == baseUri.scheme &&
        reqUri.host == baseUri.host &&
        reqUri.port == baseUri.port;
  }

  bool _isPublicBypass(RequestOptions options) {
    if (options.extra['skipAuth'] == true) {
      return true;
    }

    var normalized = options.uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (normalized.isEmpty) {
      normalized = '/';
    }

    final baseUri = Uri.tryParse(_dio.options.baseUrl);
    final basePath = (baseUri?.path ?? '').replaceFirst(RegExp(r'/+$'), '');
    if (basePath.isNotEmpty &&
        (normalized == basePath || normalized.startsWith('$basePath/'))) {
      normalized = normalized.substring(basePath.length);
    } else if (normalized == '/api/v1' || normalized.startsWith('/api/v1/')) {
      normalized = normalized.substring('/api/v1'.length);
    }

    if (normalized.isEmpty) {
      normalized = '/';
    }
    return _publicPaths.contains(normalized);
  }

  String? _extractCode(dynamic data) {
    if (data is Map<String, dynamic> &&
        data['code'] is String &&
        (data['code'] as String).trim().isNotEmpty) {
      return (data['code'] as String).trim();
    }
    return null;
  }

  String? _extractMessage(dynamic data) {
    if (data is Map<String, dynamic> &&
        data['message'] is String &&
        (data['message'] as String).trim().isNotEmpty) {
      return (data['message'] as String).trim();
    }
    return null;
  }
}
