import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

enum CustomerOrdersStatus {
  initial,
  loading,
  populated,
  empty,
  error,
}

class CustomerOrdersState extends Equatable {
  const CustomerOrdersState({
    this.status = CustomerOrdersStatus.initial,
    this.activeTab = CustomerOrderTab.all,
    this.searchQuery = '',
    this.orders = const [],
    this.page = 1,
    this.total = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.busyOrderId,
    this.failure,
    this.actionMessage,
    this.actionError,
  });

  final CustomerOrdersStatus status;
  final CustomerOrderTab activeTab;
  final String searchQuery;
  final List<OrderSummary> orders;
  final int page;
  final int total;
  final bool hasMore;
  final bool isLoadingMore;
  final int? busyOrderId;
  final AppFailure? failure;
  final String? actionMessage;
  final String? actionError;

  CustomerOrdersState copyWith({
    CustomerOrdersStatus? status,
    CustomerOrderTab? activeTab,
    String? searchQuery,
    List<OrderSummary>? orders,
    int? page,
    int? total,
    bool? hasMore,
    bool? isLoadingMore,
    int? busyOrderId,
    bool clearBusyOrderId = false,
    AppFailure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
    String? actionError,
    bool clearActionError = false,
  }) {
    return CustomerOrdersState(
      status: status ?? this.status,
      activeTab: activeTab ?? this.activeTab,
      searchQuery: searchQuery ?? this.searchQuery,
      orders: orders ?? this.orders,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      busyOrderId: clearBusyOrderId ? null : (busyOrderId ?? this.busyOrderId),
      failure: clearFailure ? null : (failure ?? this.failure),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }

  @override
  List<Object?> get props => [
        status,
        activeTab,
        searchQuery,
        orders,
        page,
        total,
        hasMore,
        isLoadingMore,
        busyOrderId,
        failure,
        actionMessage,
        actionError,
      ];
}
