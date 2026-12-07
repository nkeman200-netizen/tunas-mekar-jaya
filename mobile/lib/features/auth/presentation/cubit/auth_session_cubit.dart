import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';

/// Sumber kebenaran tunggal sesi autentikasi global (`Bootstrapping | Authenticated | Guest`).
class AuthSessionCubit extends Cubit<AuthSessionState> {
  AuthSessionCubit({
    required this._repository,
    required this._tokenStorage,
    required SessionExpiryNotifier sessionExpiryNotifier,
    this._onBeforeLogout,
    this._minSplashDuration = const Duration(milliseconds: 1200),
  }) : super(const AuthSessionBootstrapping()) {
    _expirySub = sessionExpiryNotifier.stream.listen(_onSessionExpired);
  }

  final AuthRepository _repository;
  final TokenStorage _tokenStorage;
  final Future<void> Function()? _onBeforeLogout;
  final Duration _minSplashDuration;
  late final StreamSubscription<SessionExpiredEvent> _expirySub;

  bool _isLoggingOut = false;
  String? _pendingBootstrapNotice;

  /// Menentukan apakah AuthInterceptor boleh menyisipkan Bearer token (anti token dorman di Guest).
  bool get shouldAttachAuth => switch (state) {
        AuthSessionAuthenticated() => true,
        AuthSessionBootstrapping() => true,
        AuthSessionGuest(:final isRetryingOffline) => isRetryingOffline,
      };

  Future<void> bootstrap() async {
    _pendingBootstrapNotice = null;

    final minDelay = _minSplashDuration > Duration.zero
        ? Future<void>.delayed(_minSplashDuration)
        : Future<void>.value();

    final accessToken = await _tokenStorage.readAccessToken();
    final refreshToken = await _tokenStorage.readRefreshToken();

    // Tangkap epoch SETELAH membaca storage agar self-heal PlatformException tidak membekukan Splash.
    final postReadEpoch = _tokenStorage.sessionEpoch;

    if ((accessToken == null || accessToken.isEmpty) &&
        (refreshToken == null || refreshToken.isEmpty)) {
      await minDelay;
      if (!isClosed &&
          state is! AuthSessionAuthenticated &&
          _tokenStorage.sessionEpoch == postReadEpoch) {
        emit(const AuthSessionGuest());
      }
      return;
    }

    final result = await _repository.fetchCurrentUser();
    await minDelay;
    if (isClosed) {
      return;
    }

    await _applyFetchResult(result, startEpoch: postReadEpoch);
  }

  Future<void> retryBootstrap() async {
    final current = state;
    if (current is! AuthSessionGuest ||
        !current.isOffline ||
        current.isRetryingOffline ||
        _isLoggingOut) {
      return;
    }

    final startEpoch = _tokenStorage.sessionEpoch;
    _pendingBootstrapNotice = null;

    if (!isClosed) {
      emit(const AuthSessionGuest(isOffline: true, isRetryingOffline: true));
    }

    final result = await _repository.fetchCurrentUser();
    if (isClosed) {
      return;
    }

    await _applyFetchResult(result, startEpoch: startEpoch);
  }

  void onAuthenticated(AuthUser user) {
    _pendingBootstrapNotice = null;
    if (!isClosed) {
      emit(AuthSessionAuthenticated(user));
    }
  }

  void updateAuthenticatedUser(AuthUser user) {
    if (!isClosed && state is AuthSessionAuthenticated) {
      emit(AuthSessionAuthenticated(user));
    }
  }

  void clearNotice() {
    final current = state;
    if (!isClosed && current is AuthSessionGuest && current.notice != null) {
      emit(
        AuthSessionGuest(
          isOffline: current.isOffline,
          isRetryingOffline: current.isRetryingOffline,
        ),
      );
    }
  }

  Future<void> logout() async {
    if (_isLoggingOut) {
      return;
    }
    _isLoggingOut = true;
    _pendingBootstrapNotice = null;
    try {
      try {
        await _onBeforeLogout?.call().timeout(const Duration(seconds: 3));
      } catch (_) {
        // Kegagalan deaktivasi FCM token tidak boleh memblokir proses logout.
      }
      await _repository.logout();
      if (!isClosed) {
        emit(const AuthSessionGuest());
      }
    } finally {
      _isLoggingOut = false;
    }
  }

  Future<void> _applyFetchResult(
    ApiResult<AuthUser> result, {
    required int startEpoch,
  }) async {
    // Guard C3: jika user sudah login di tengah bootstrap/retry, JANGAN timpa sesi baru!
    if (state is AuthSessionAuthenticated || _isLoggingOut) {
      _pendingBootstrapNotice = null;
      return;
    }

    switch (result) {
      case ApiSuccess<AuthUser>(:final data):
        if (_tokenStorage.sessionEpoch == startEpoch) {
          _pendingBootstrapNotice = null;
          emit(AuthSessionAuthenticated(data));
        }
      case ApiError<AuthUser>(:final failure):
        final capturedNotice = _pendingBootstrapNotice;
        _pendingBootstrapNotice = null;
        switch (failure) {
          case AuthFailure():
          case ForbiddenFailure():
          case ValidationFailure():
            if (_tokenStorage.sessionEpoch == startEpoch) {
              await _tokenStorage.clearTokens();
            }
            if (!isClosed && state is! AuthSessionAuthenticated) {
              emit(AuthSessionGuest(notice: capturedNotice));
            }
          case NetworkFailure():
          case RateLimitFailure():
          case ServerFailure():
            if (capturedNotice != null) {
              if (!isClosed && state is! AuthSessionAuthenticated) {
                emit(AuthSessionGuest(notice: capturedNotice));
              }
            } else if (!isClosed &&
                state is! AuthSessionAuthenticated &&
                _tokenStorage.sessionEpoch == startEpoch) {
              // Opsi B: token lokal tetap dijaga & masuk etalase dengan banner offline inline.
              emit(const AuthSessionGuest(isOffline: true));
            }
        }
    }
  }

  void _onSessionExpired(SessionExpiredEvent event) {
    if (isClosed || _isLoggingOut) {
      return;
    }
    final current = state;
    if (current is AuthSessionBootstrapping ||
        (current is AuthSessionGuest && current.isRetryingOffline)) {
      // Tahan notice agar bootstrap/retryBootstrap menuntaskan fase tanpa menimpa notice.
      _pendingBootstrapNotice = event.message;
      return;
    }
    if (current is AuthSessionAuthenticated) {
      emit(AuthSessionGuest(notice: event.message));
    }
  }

  @override
  Future<void> close() async {
    await _expirySub.cancel();
    return super.close();
  }
}
