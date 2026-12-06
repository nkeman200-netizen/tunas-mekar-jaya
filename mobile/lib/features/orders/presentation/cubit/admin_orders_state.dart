import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

enum AdminOrdersStatus {
  initial,
  loading,
  populated,
  empty,
  error,
}

class AdminOrdersState extends Equatable {
  const AdminOrdersState({
    this.status = AdminOrdersStatus.initial,
    this.activeTab = AdminOrderTab.all,
    this.searchQuery = '',
    this.orders = const [],
    this.page = 1,
    this.total = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.failure,
    this.actionError,
  });

  final AdminOrdersStatus status;
  final AdminOrderTab activeTab;
  final String searchQuery;
  final List<OrderSummary> orders;
  final int page;
  final int total;
  final bool hasMore;
  final bool isLoadingMore;
  final AppFailure? failure;
  final String? actionError;

  AdminOrdersState copyWith({
    AdminOrdersStatus? status,
    AdminOrderTab? activeTab,
    String? searchQuery,
    List<OrderSummary>? orders,
    int? page,
    int? total,
    bool? hasMore,
    bool? isLoadingMore,
    AppFailure? failure,
    bool clearFailure = false,
    String? actionError,
    bool clearActionError = false,
  }) {
    return AdminOrdersState(
      status: status ?? this.status,
      activeTab: activeTab ?? this.activeTab,
      searchQuery: searchQuery ?? this.searchQuery,
      orders: orders ?? this.orders,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      failure: clearFailure ? null : (failure ?? this.failure),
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
        failure,
        actionError,
      ];
}
