import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

enum OwnerCancellationsStatus { initial, loading, populated, empty, error }

class OwnerCancellationsState extends Equatable {
  const OwnerCancellationsState({
    this.status = OwnerCancellationsStatus.initial,
    this.activeTab = OwnerCancellationTab.pending,
    this.searchQuery = '',
    this.orders = const [],
    this.page = 1,
    this.total = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.busyOrderId,
    this.failure,
    this.actionError,
    this.actionMessage,
  });

  final OwnerCancellationsStatus status;
  final OwnerCancellationTab activeTab;
  final String searchQuery;
  final List<OrderSummary> orders;
  final int page;
  final int total;
  final bool hasMore;
  final bool isLoadingMore;
  final int? busyOrderId;
  final AppFailure? failure;
  final String? actionError;
  final String? actionMessage;

  OwnerCancellationsState copyWith({
    OwnerCancellationsStatus? status,
    OwnerCancellationTab? activeTab,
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
    String? actionError,
    bool clearActionError = false,
    String? actionMessage,
    bool clearActionMessage = false,
  }) {
    return OwnerCancellationsState(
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
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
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
        actionError,
        actionMessage,
      ];
}
