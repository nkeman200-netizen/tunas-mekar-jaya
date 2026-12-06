import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

enum CustomerOrderDetailStatus {
  initial,
  loading,
  populated,
  error,
}

class CustomerOrderDetailState extends Equatable {
  const CustomerOrderDetailState({
    this.status = CustomerOrderDetailStatus.initial,
    this.order,
    this.isActionSubmitting = false,
    this.failure,
    this.actionMessage,
    this.actionError,
  });

  final CustomerOrderDetailStatus status;
  final OrderSummary? order;
  final bool isActionSubmitting;
  final AppFailure? failure;
  final String? actionMessage;
  final String? actionError;

  CustomerOrderDetailState copyWith({
    CustomerOrderDetailStatus? status,
    OrderSummary? order,
    bool? isActionSubmitting,
    AppFailure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
    String? actionError,
    bool clearActionError = false,
  }) {
    return CustomerOrderDetailState(
      status: status ?? this.status,
      order: order ?? this.order,
      isActionSubmitting: isActionSubmitting ?? this.isActionSubmitting,
      failure: clearFailure ? null : (failure ?? this.failure),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }

  @override
  List<Object?> get props => [
        status,
        order,
        isActionSubmitting,
        failure,
        actionMessage,
        actionError,
      ];
}
