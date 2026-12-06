import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';

class PaymentStatusState extends Equatable {
  const PaymentStatusState({
    required this.orderId,
    this.order,
    this.isLoading = false,
    this.isRequestingToken = false,
    this.isSyncing = false,
    this.snapLaunchNonce = 0,
    this.remainingSeconds = 0,
    this.expirySyncExhausted = false,
    this.errorMessage,
    this.bannerMessage,
    this.isBannerError = false,
  });

  final int orderId;
  final OrderSummary? order;
  final bool isLoading;
  final bool isRequestingToken;
  final bool isSyncing;
  final int snapLaunchNonce;
  final int remainingSeconds;
  final bool expirySyncExhausted;
  final String? errorMessage;
  final String? bannerMessage;
  final bool isBannerError;

  bool get isBusy => isLoading || isRequestingToken || isSyncing;

  bool get canRetryChangeMethod =>
      order != null &&
      order!.status == 'pending_payment' &&
      order!.paymentStatus == 'failed' &&
      remainingSeconds > 0;

  bool get isLatePaymentPendingRefund =>
      order != null &&
      order!.status == 'cancelled' &&
      order!.paymentStatus == 'paid';

  PaymentViewCategory get viewCategory {
    if (isLoading && order == null) {
      return PaymentViewCategory.loading;
    }
    if (order == null) {
      return PaymentViewCategory.error;
    }
    final current = order!;
    if (current.status == 'cancelled') {
      return PaymentViewCategory.failedOrExpired;
    }
    if (current.paymentStatus == 'paid' ||
        current.status == 'processing' ||
        current.status == 'shipped' ||
        current.status == 'ready_for_pickup' ||
        current.status == 'completed') {
      return PaymentViewCategory.success;
    }
    if (current.paymentStatus == 'failed') {
      return PaymentViewCategory.failedOrExpired;
    }
    return PaymentViewCategory.waiting;
  }

  String get formattedCountdown => formatMmSs(remainingSeconds);

  /// Memformat total detik ke `MM:SS` menggunakan total menit agar 3600 detik tampil `60:00`.
  static String formatMmSs(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = safe ~/ 60;
    final seconds = safe % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  PaymentStatusState copyWith({
    OrderSummary? order,
    bool? isLoading,
    bool? isRequestingToken,
    bool? isSyncing,
    int? snapLaunchNonce,
    int? remainingSeconds,
    bool? expirySyncExhausted,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? bannerMessage,
    bool clearBannerMessage = false,
    bool? isBannerError,
  }) {
    return PaymentStatusState(
      orderId: orderId,
      order: order ?? this.order,
      isLoading: isLoading ?? this.isLoading,
      isRequestingToken: isRequestingToken ?? this.isRequestingToken,
      isSyncing: isSyncing ?? this.isSyncing,
      snapLaunchNonce: snapLaunchNonce ?? this.snapLaunchNonce,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      expirySyncExhausted: expirySyncExhausted ?? this.expirySyncExhausted,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      bannerMessage:
          clearBannerMessage ? null : (bannerMessage ?? this.bannerMessage),
      isBannerError: isBannerError ?? this.isBannerError,
    );
  }

  @override
  List<Object?> get props => [
        orderId,
        order,
        isLoading,
        isRequestingToken,
        isSyncing,
        snapLaunchNonce,
        remainingSeconds,
        expirySyncExhausted,
        errorMessage,
        bannerMessage,
        isBannerError,
      ];
}
