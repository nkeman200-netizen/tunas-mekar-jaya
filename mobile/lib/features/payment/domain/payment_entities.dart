import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

enum PaymentViewCategory {
  loading,
  waiting,
  success,
  failedOrExpired,
  error,
}

class OrderPaymentArgs extends Equatable {
  const OrderPaymentArgs({
    this.initialOrder,
    this.autoOpenSnap = false,
  });

  final OrderSummary? initialOrder;
  final bool autoOpenSnap;

  @override
  List<Object?> get props => [initialOrder, autoOpenSnap];
}

class PaymentTokenResult extends Equatable {
  const PaymentTokenResult({
    required this.order,
    required this.reused,
    required this.midtransOrderId,
    required this.paymentAttempt,
  });

  final OrderSummary order;
  final bool reused;
  final String midtransOrderId;
  final int paymentAttempt;

  @override
  List<Object?> get props => [order, reused, midtransOrderId, paymentAttempt];
}

class PaymentSyncResult extends Equatable {
  const PaymentSyncResult({
    required this.order,
    required this.gatewaySynced,
  });

  final OrderSummary order;
  final bool gatewaySynced;

  @override
  List<Object?> get props => [order, gatewaySynced];
}
