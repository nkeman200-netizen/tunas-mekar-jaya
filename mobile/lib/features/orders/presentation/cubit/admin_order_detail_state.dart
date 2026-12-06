import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

enum AdminOrderDetailStatus {
  initial,
  loading,
  populated,
  error,
}

class AdminOrderDetailState extends Equatable {
  const AdminOrderDetailState({
    this.status = AdminOrderDetailStatus.initial,
    this.order,
    this.isSubmitting = false,
    this.failure,
    this.actionMessage,
    this.actionError,
  });

  final AdminOrderDetailStatus status;
  final OrderSummary? order;
  final bool isSubmitting;
  final AppFailure? failure;
  final String? actionMessage;
  final String? actionError;

  AdminOrderDetailState copyWith({
    AdminOrderDetailStatus? status,
    OrderSummary? order,
    bool? isSubmitting,
    AppFailure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
    String? actionError,
    bool clearActionError = false,
  }) {
    return AdminOrderDetailState(
      status: status ?? this.status,
      order: order ?? this.order,
      isSubmitting: isSubmitting ?? this.isSubmitting,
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
        isSubmitting,
        failure,
        actionMessage,
        actionError,
      ];
}
