import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';

class CustomerOrdersCubit extends Cubit<CustomerOrdersState> {
  CustomerOrdersCubit(this._repository, {this.perPage = 20})
      : super(const CustomerOrdersState());

  final OrdersRepository _repository;
  final int perPage;
  int _requestSeq = 0;

  Future<void> loadOrders() => _fetchPage(
        tab: state.activeTab,
        query: state.searchQuery,
        showLoading: true,
      );

  Future<void> refresh() => _fetchPage(
        tab: state.activeTab,
        query: state.searchQuery,
        showLoading: false,
      );

  Future<void> selectTab(CustomerOrderTab tab) => _fetchPage(
        tab: tab,
        query: state.searchQuery,
        showLoading: true,
      );

  Future<void> search(String query) async {
    final trimmed = query.trim();
    final safeQuery = trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
    await _fetchPage(tab: state.activeTab, query: safeQuery, showLoading: true);
  }

  Future<void> resetFilters() =>
      _fetchPage(tab: CustomerOrderTab.all, query: '', showLoading: true);

  Future<void> _fetchPage({
    required CustomerOrderTab tab,
    required String query,
    required bool showLoading,
    bool preserveActionMessage = false,
    bool preserveActionError = false,
  }) async {
    final seq = ++_requestSeq;
    emit(
      state.copyWith(
        activeTab: tab,
        searchQuery: query,
        status: showLoading ? CustomerOrdersStatus.loading : state.status,
        isLoadingMore: false,
        clearFailure: true,
        clearActionError: !preserveActionError,
        clearActionMessage: !preserveActionMessage,
      ),
    );

    final result = await _repository.fetchCustomerOrders(
      tab: tab,
      page: 1,
      perPage: perPage,
      query: query,
    );
    if (isClosed || seq != _requestSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: data.items.isEmpty
                ? CustomerOrdersStatus.empty
                : CustomerOrdersStatus.populated,
            orders: data.items,
            page: data.page,
            total: data.total,
            hasMore: data.hasMore,
            isLoadingMore: false,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            status: CustomerOrdersStatus.error,
            failure: failure,
            isLoadingMore: false,
          ),
        );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore ||
        !state.hasMore ||
        state.status != CustomerOrdersStatus.populated) {
      return;
    }

    final seq = _requestSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearActionError: true));

    final result = await _repository.fetchCustomerOrders(
      tab: state.activeTab,
      page: nextPage,
      perPage: perPage,
      query: state.searchQuery,
    );
    if (isClosed || seq != _requestSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final merged = mergeUniqueOrders(state.orders, data.items);
        emit(
          state.copyWith(
            orders: merged,
            page: data.page,
            total: data.total,
            hasMore: data.hasMore,
            isLoadingMore: false,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isLoadingMore: false,
            actionError: failure.message,
          ),
        );
    }
  }

  Future<bool> confirmReceived(int orderId) async {
    if (state.busyOrderId != null) {
      return false;
    }

    emit(
      state.copyWith(
        busyOrderId: orderId,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.confirmReceived(orderId);
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final updatedList = _replaceOrFilterOrder(data);
        final shouldRefetchNextBatch =
            updatedList.isEmpty && state.hasMore;
        emit(
          state.copyWith(
            status: updatedList.isEmpty && !shouldRefetchNextBatch
                ? CustomerOrdersStatus.empty
                : CustomerOrdersStatus.populated,
            orders: updatedList,
            total: state.activeTab == CustomerOrderTab.inDelivery
                ? (state.total > 0 ? state.total - 1 : 0)
                : state.total,
            clearBusyOrderId: true,
            actionMessage: 'Pesanan berhasil dikonfirmasi telah diterima.',
          ),
        );
        if (shouldRefetchNextBatch) {
          await _fetchPage(
            tab: state.activeTab,
            query: state.searchQuery,
            showLoading: true,
            preserveActionMessage: true,
          );
        }
        return true;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            clearBusyOrderId: true,
            actionError: failure.message,
          ),
        );
        return false;
    }
  }

  Future<BuyAgainResult?> buyAgain(int orderId) async {
    if (state.busyOrderId != null) {
      return null;
    }

    emit(
      state.copyWith(
        busyOrderId: orderId,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.buyAgain(orderId);
    if (isClosed) {
      return null;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final skippedNote = data.skippedItems.isNotEmpty
            ? ' (${data.skippedItems.length} item tidak tersedia dilewati)'
            : '';
        emit(
          state.copyWith(
            clearBusyOrderId: true,
            actionMessage:
                '${data.addedItems.length} produk ditambahkan ke keranjang.$skippedNote',
          ),
        );
        return data;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            clearBusyOrderId: true,
            actionError: failure.message,
          ),
        );
        return null;
    }
  }

  Future<bool> cancelOrder({
    required int orderId,
    String? reason,
  }) async {
    if (state.busyOrderId != null) {
      return false;
    }

    final originSeq = _requestSeq;
    final originTab = state.activeTab;

    emit(
      state.copyWith(
        busyOrderId: orderId,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.cancelCustomerOrder(
      orderId: orderId,
      reason: reason,
    );
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final msg = data.status == 'cancel_requested'
            ? 'Pengajuan pembatalan dikirim ke Owner Toko.'
            : 'Pesanan berhasil dibatalkan dan stok dikembalikan.';
        if (originSeq != _requestSeq || state.activeTab != originTab) {
          emit(state.copyWith(clearBusyOrderId: true, actionMessage: msg));
          return true;
        }
        final stillMatches = _matchesActiveTab(data);
        final updatedList = stillMatches
            ? state.orders
                .map((e) => e.id == data.id ? data : e)
                .toList(growable: false)
            : state.orders
                .where((e) => e.id != data.id)
                .toList(growable: false);
        final shouldRefetchNextBatch = updatedList.isEmpty && state.hasMore;
        emit(
          state.copyWith(
            status: updatedList.isEmpty && !shouldRefetchNextBatch
                ? CustomerOrdersStatus.empty
                : CustomerOrdersStatus.populated,
            orders: updatedList,
            total: !stillMatches && state.total > 0
                ? state.total - 1
                : state.total,
            clearBusyOrderId: true,
            actionMessage: msg,
          ),
        );
        if (shouldRefetchNextBatch) {
          await _fetchPage(
            tab: state.activeTab,
            query: state.searchQuery,
            showLoading: true,
            preserveActionMessage: true,
          );
        }
        return true;
      case ApiError(:final failure):
        final isExpired = failure is ServerFailure &&
            failure.code == 'ORDER_PAYMENT_EXPIRED';
        emit(
          state.copyWith(
            clearBusyOrderId: true,
            actionError: failure.message,
          ),
        );
        if (isExpired) {
          await _fetchPage(
            tab: state.activeTab,
            query: state.searchQuery,
            showLoading: false,
            preserveActionError: true,
          );
        }
        return false;
    }
  }

  void clearFeedback() {
    emit(state.copyWith(clearActionError: true, clearActionMessage: true));
  }

  bool _matchesActiveTab(OrderSummary order) {
    switch (state.activeTab) {
      case CustomerOrderTab.all:
        return true;
      case CustomerOrderTab.unpaid:
        return order.status == 'pending_payment';
      case CustomerOrderTab.processing:
        return order.status == 'processing' ||
            order.status == 'cancel_requested';
      case CustomerOrderTab.inDelivery:
        return order.status == 'shipped' ||
            order.status == 'ready_for_pickup';
      case CustomerOrderTab.completed:
        return order.status == 'completed';
      case CustomerOrderTab.cancelled:
        return order.status == 'cancelled';
    }
  }

  List<OrderSummary> _replaceOrFilterOrder(OrderSummary updated) {
    if (state.activeTab == CustomerOrderTab.inDelivery) {
      return state.orders.where((e) => e.id != updated.id).toList();
    }
    return state.orders
        .map((e) => e.id == updated.id ? updated : e)
        .toList(growable: false);
  }
}
