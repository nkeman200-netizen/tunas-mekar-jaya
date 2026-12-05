import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_state.dart';

/// Mengelola verifikasi OTP + countdown live (10 menit TTL & 60 detik cooldown).
class ResetPasswordCubit extends Cubit<ResetPasswordState> {
  ResetPasswordCubit(
    this._repository, {
    bool otpJustSent = false,
    int? initialTtlSeconds,
    int? initialResendCooldownSeconds,
    this._tickDuration = const Duration(seconds: 1),
  }) : super(
          ResetPasswordState(
            showOtpSentBanner: otpJustSent,
            ttlSeconds: initialTtlSeconds ?? (otpJustSent ? defaultTtlSeconds : 0),
            resendCooldownSeconds: initialResendCooldownSeconds ??
                (otpJustSent ? defaultResendCooldownSeconds : 0),
          ),
        ) {
    if (state.ttlSeconds > 0 || state.resendCooldownSeconds > 0) {
      _startTicker();
    }
  }

  /// Sinkron `OTP_TTL_MINUTES = 10` di `PasswordResetService.php`.
  static const int defaultTtlSeconds = 600;

  /// Sinkron `OTP_COOLDOWN_SECONDS = 60` di `PasswordResetService.php`.
  static const int defaultResendCooldownSeconds = 60;

  final AuthRepository _repository;
  final Duration _tickDuration;
  Timer? _timer;

  Future<void> submit({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    if (state.isBusy) {
      return;
    }

    emit(
      state.copyWith(
        status: ResetPasswordStatus.submitting,
        clearFailure: true,
      ),
    );

    final result = await _repository.resetPassword(
      email: email.trim(),
      otp: otp.trim(),
      newPassword: newPassword,
    );

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        _timer?.cancel();
        emit(
          state.copyWith(
            status: ResetPasswordStatus.success,
            clearFailure: true,
          ),
        );
      case ApiError<void>(:final failure):
        emit(
          state.copyWith(
            status: ResetPasswordStatus.failure,
            failure: failure,
          ),
        );
    }
  }

  Future<void> resendOtp({required String email}) async {
    if (!state.canResend) {
      return;
    }

    emit(
      state.copyWith(
        status: ResetPasswordStatus.resending,
        clearFailure: true,
      ),
    );

    final result = await _repository.forgotPassword(email: email.trim());
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        emit(
          state.copyWith(
            status: ResetPasswordStatus.initial,
            showOtpSentBanner: true,
            ttlSeconds: defaultTtlSeconds,
            resendCooldownSeconds: defaultResendCooldownSeconds,
            clearFailure: true,
          ),
        );
        _startTicker();
      case ApiError<void>(:final failure):
        emit(
          state.copyWith(
            status: ResetPasswordStatus.failure,
            failure: failure,
          ),
        );
    }
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(_tickDuration, (_) {
      if (isClosed) {
        _timer?.cancel();
        return;
      }

      final nextTtl = state.ttlSeconds > 0 ? state.ttlSeconds - 1 : 0;
      final nextCooldown =
          state.resendCooldownSeconds > 0 ? state.resendCooldownSeconds - 1 : 0;

      emit(
        state.copyWith(
          ttlSeconds: nextTtl,
          resendCooldownSeconds: nextCooldown,
        ),
      );

      if (nextTtl == 0 && nextCooldown == 0) {
        _timer?.cancel();
      }
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
