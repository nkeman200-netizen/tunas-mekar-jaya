import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_state.dart';

class PaymentStatusCubit extends Cubit<PaymentStatusState> {
  PaymentStatusCubit({
    required int orderId,
    required this.repository,
    DateTime Function()? clock,
    this.expiryBackoffDelay = const Duration(seconds: 3),
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        super(PaymentStatusState(orderId: orderId, isLoading: true));

  static const int _maxExpiryRetryCount = 2;

  final PaymentRepository repository;
  final DateTime Function() _clock;
  final Duration expiryBackoffDelay;

  Timer? _countdownTimer;
  Timer? _expiryRetryTimer;
  bool _autoOpenConsumed = false;
  int _expiryRetryCount = 0;

  Future<void> initialize({
    OrderSummary? initialOrder,
    bool autoOpenSnap = false,
  }) async {
    if (initialOrder != null) {
      final rem = _computeRemainingSeconds(initialOrder);
      emit(
        state.copyWith(
          order: initialOrder,
          isLoading: false,
          remainingSeconds: rem,
          expirySyncExhausted: false,
          clearErrorMessage: true,
        ),
      );
      _manageCountdownForOrder(initialOrder);
    } else {
      await loadOrderDetail();
    }

    final current = state.order;
    if (autoOpenSnap &&
        !_autoOpenConsumed &&
        current != null &&
        current.status == 'pending_payment' &&
        (current.paymentStatus == 'unpaid' ||
            current.paymentStatus == 'failed')) {
      _autoOpenConsumed = true;
      await openPayment();
    }
  }

  Future<void> loadOrderDetail({
    bool clearBanner = true,
    bool fromExpiryTimer = false,
  }) async {
    if (state.order == null) {
      emit(state.copyWith(isLoading: true, clearErrorMessage: true));
    }

    final res = await repository.getOrderDetail(state.orderId);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<OrderSummary>(data: final order):
        final rem = _computeRemainingSeconds(order);
        final isTerminal = order.status != 'pending_payment';
        emit(
          state.copyWith(
            order: order,
            isLoading: false,
            remainingSeconds: rem,
            expirySyncExhausted: isTerminal ? false : null,
            clearErrorMessage: true,
            clearBannerMessage: clearBanner || isTerminal,
          ),
        );
        _manageCountdownForOrder(
          order,
          scheduleExpiryCheck: !fromExpiryTimer,
        );
      case ApiError<OrderSummary>(failure: final failure):
        emit(
          state.copyWith(
            isLoading: false,
            errorMessage: state.order == null ? failure.message : null,
            bannerMessage: state.order != null ? failure.message : null,
            isBannerError: state.order != null,
          ),
        );
    }
  }

  Future<void> openPayment() async {
    if (state.isRequestingToken || state.isSyncing) return;

    emit(
      state.copyWith(
        isRequestingToken: true,
        clearBannerMessage: true,
      ),
    );

    final res = await repository.createOrGetSnapToken(state.orderId);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<PaymentTokenResult>(data: final result):
        final updatedOrder = result.order;
        final rem = _computeRemainingSeconds(updatedOrder);
        final hasRedirectUrl = updatedOrder.snapRedirectUrl != null &&
            updatedOrder.snapRedirectUrl!.trim().isNotEmpty;

        emit(
          state.copyWith(
            order: updatedOrder,
            isRequestingToken: false,
            remainingSeconds: rem,
            expirySyncExhausted: false,
            snapLaunchNonce:
                hasRedirectUrl ? state.snapLaunchNonce + 1 : state.snapLaunchNonce,
            bannerMessage: hasRedirectUrl
                ? null
                : 'Tautan halaman pembayaran Midtrans belum tersedia.',
            isBannerError: !hasRedirectUrl,
            clearBannerMessage: hasRedirectUrl,
          ),
        );
        _manageCountdownForOrder(updatedOrder);
      case ApiError<PaymentTokenResult>(failure: final failure):
        final isStateConflict = failure.statusCode == 409 ||
            failure.code == 'ORDER_PAYMENT_EXPIRED' ||
            failure.code == 'ORDER_NOT_PAYABLE';
        emit(
          state.copyWith(
            isRequestingToken: false,
            bannerMessage: isStateConflict ? null : failure.message,
            isBannerError: !isStateConflict,
            clearBannerMessage: isStateConflict,
          ),
        );
        if (isStateConflict) {
          await loadOrderDetail(clearBanner: true);
        }
    }
  }

  Future<void> syncPaymentStatus() async {
    if (state.isSyncing || state.isRequestingToken) return;

    emit(
      state.copyWith(
        isSyncing: true,
        clearBannerMessage: true,
      ),
    );

    final res = await repository.syncPaymentStatus(state.orderId);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<PaymentSyncResult>(data: final result):
        final updatedOrder = result.order;
        final rem = _computeRemainingSeconds(updatedOrder);
        final isTerminal = updatedOrder.status != 'pending_payment';
        String? infoMessage;
        if (!result.gatewaySynced && !isTerminal) {
          infoMessage =
              'Pembayaran belum dipilih atau masih diproses. Anda dapat melanjutkan melalui tombol Bayar via Midtrans Snap.';
        }
        emit(
          state.copyWith(
            order: updatedOrder,
            isSyncing: false,
            remainingSeconds: rem,
            expirySyncExhausted: isTerminal ? false : null,
            bannerMessage: infoMessage,
            isBannerError: false,
            clearBannerMessage: infoMessage == null,
          ),
        );
        _manageCountdownForOrder(updatedOrder);
      case ApiError<PaymentSyncResult>(failure: final failure):
        emit(
          state.copyWith(
            isSyncing: false,
            bannerMessage: failure.message,
            isBannerError: true,
          ),
        );
    }
  }

  void _manageCountdownForOrder(
    OrderSummary order, {
    bool scheduleExpiryCheck = true,
  }) {
    if (order.status != 'pending_payment') {
      _expiryRetryCount = 0;
      _stopAllTimers();
      return;
    }

    final rem = _computeRemainingSeconds(order);
    if (rem <= 0) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      if (scheduleExpiryCheck) {
        _scheduleBoundedExpiryCheck();
      }
      return;
    }

    _expiryRetryCount = 0;
    _expiryRetryTimer?.cancel();
    _expiryRetryTimer = null;

    _countdownTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => _onCountdownTick(),
    );
  }

  void _onCountdownTick() {
    if (isClosed) {
      _stopAllTimers();
      return;
    }

    final current = state.order;
    if (current == null || current.status != 'pending_payment') {
      _stopAllTimers();
      return;
    }

    final rem = _computeRemainingSeconds(current);
    if (rem != state.remainingSeconds) {
      emit(state.copyWith(remainingSeconds: rem));
    }

    if (rem <= 0) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      _scheduleBoundedExpiryCheck();
    }
  }

  void _scheduleBoundedExpiryCheck() {
    if (_expiryRetryTimer?.isActive ?? false) return;

    if (_expiryRetryCount >= _maxExpiryRetryCount) {
      if (!isClosed && !state.expirySyncExhausted) {
        emit(
          state.copyWith(
            expirySyncExhausted: true,
            bannerMessage:
                'Batas waktu countdown tercapai. Tekan Periksa Status Pembayaran untuk menyegarkan status terbaru.',
            isBannerError: false,
          ),
        );
      }
      return;
    }

    final attemptIndex = _expiryRetryCount;
    _expiryRetryCount++;
    final delay = attemptIndex == 0 ? Duration.zero : expiryBackoffDelay;

    _expiryRetryTimer = Timer(delay, () async {
      _expiryRetryTimer = null;
      if (isClosed) return;
      await loadOrderDetail(clearBanner: false, fromExpiryTimer: true);
      if (isClosed) return;
      final refreshed = state.order;
      if (refreshed != null &&
          refreshed.status == 'pending_payment' &&
          _computeRemainingSeconds(refreshed) <= 0) {
        _scheduleBoundedExpiryCheck();
      }
    });
  }

  int _computeRemainingSeconds(OrderSummary order) {
    if (order.status != 'pending_payment') {
      return 0;
    }
    final rawExpiry = order.expiresAt;
    if (rawExpiry == null || rawExpiry.trim().isEmpty) {
      return 0;
    }
    final parsed = DateTime.tryParse(rawExpiry.trim());
    if (parsed == null) {
      return 0;
    }

    final nowUtc = _clock().toUtc();
    final expiresUtc = parsed.toUtc();
    final diff = expiresUtc.difference(nowUtc).inSeconds;
    if (diff <= 0) return 0;
    if (diff > 3600) return 3600;
    return diff;
  }

  void _stopAllTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _expiryRetryTimer?.cancel();
    _expiryRetryTimer = null;
  }

  @override
  Future<void> close() {
    _stopAllTimers();
    return super.close();
  }
}
