import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';

enum ResetPasswordStatus { initial, submitting, resending, success, failure }

class ResetPasswordState extends Equatable {
  const ResetPasswordState({
    this.status = ResetPasswordStatus.initial,
    this.showOtpSentBanner = false,
    this.ttlSeconds = 0,
    this.resendCooldownSeconds = 0,
    this.failure,
  });

  final ResetPasswordStatus status;
  final bool showOtpSentBanner;
  final int ttlSeconds;
  final int resendCooldownSeconds;
  final AppFailure? failure;

  bool get isBusy =>
      status == ResetPasswordStatus.submitting ||
      status == ResetPasswordStatus.resending;

  bool get canResend => resendCooldownSeconds == 0 && !isBusy;

  ResetPasswordState copyWith({
    ResetPasswordStatus? status,
    bool? showOtpSentBanner,
    int? ttlSeconds,
    int? resendCooldownSeconds,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return ResetPasswordState(
      status: status ?? this.status,
      showOtpSentBanner: showOtpSentBanner ?? this.showOtpSentBanner,
      ttlSeconds: ttlSeconds ?? this.ttlSeconds,
      resendCooldownSeconds:
          resendCooldownSeconds ?? this.resendCooldownSeconds,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
        status,
        showOtpSentBanner,
        ttlSeconds,
        resendCooldownSeconds,
        failure,
      ];
}
