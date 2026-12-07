import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';

class OwnerCancellationsCubit extends Cubit<OwnerCancellationsState> {
  OwnerCancellationsCubit(this._repository, {this.perPage = 20})
      : super(const OwnerCancellationsState());

  final OrdersRepository _repository;
  final int perPage;
  int _requestSeq = 0;

  Future<void> loadCancellations() => _fetchPage(
        tab: state.activeTab,
        query: state.searchQuery,
        showLoading: true,
      );

  Future<void> refresh() => _fetchPage(
        tab: state.activeTab,
        query: state.searchQuery,
        showLoading: false,
      );

  Future<void> selectTab(OwnerCancellationTab tab) => _fetchPage(
        tab: tab,
        query: state.searchQuery,
        showLoading: true,
      );

  Future<void> search(String query) async {
    final trimmed = query.trim();
    final safeQuery = trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
    await _fetchPage(tab: state.activeTab, query: safeQuery, showLoading: true);
  }

  Future<void> resetFilters() => _fetchPage(
        tab: OwnerCancellationTab.pending,
        query: '',
        showLoading: true,
      );

  Future<void> _fetchPage({
    required OwnerCancellationTab tab,
    required String query,
    required bool showLoading,
    bool preserveActionMessage = false,
  }) async {
    final seq = ++_requestSeq;
    emit(
      state.copyWith(
        activeTab: tab,
        searchQuery: query,
        status: showLoading ? OwnerCancellationsStatus.loading : state.status,
        isLoadingMore: false,
        clearFailure: true,
        clearActionError: true,
        clearActionMessage: !preserveActionMessage,
      ),
    );

    final result = await _repository.fetchOwnerCancellations(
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
                ? OwnerCancellationsStatus.empty
                : OwnerCancellationsStatus.populated,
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
            status: OwnerCancellationsStatus.error,
            failure: failure,
            isLoadingMore: false,
          ),
        );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore ||
        !state.hasMore ||
        state.status != OwnerCancellationsStatus.populated) {
      return;
    }

    final seq = _requestSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearActionError: true));

    final result = await _repository.fetchOwnerCancellations(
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

  Future<bool> approveCancellation(int orderId) => _runDecision(
        orderId,
        () => _repository.approveCancellation(orderId),
        'Pengajuan batal disetujui dan stok berhasil dipulihkan.',
      );

  Future<bool> rejectCancellation(int orderId) => _runDecision(
        orderId,
        () => _repository.rejectCancellation(orderId),
        'Pengajuan batal ditolak. Pesanan dilanjutkan ke proses toko.',
      );

  Future<bool> markRefundCompleted(int orderId) => _runDecision(
        orderId,
        () => _repository.markRefundCompleted(orderId),
        'Status pengembalian dana diperbarui menjadi Refund Selesai.',
      );

  Future<bool> _runDecision(
    int orderId,
    Future<ApiResult<OrderSummary>> Function() action,
    String successMessage,
  ) async {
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

    final result = await action();
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        if (originSeq != _requestSeq || state.activeTab != originTab) {
          emit(
            state.copyWith(
              clearBusyOrderId: true,
              actionMessage: successMessage,
            ),
          );
          return true;
        }
        final stillMatches = _matchesActiveTab(data);
        final updatedList = stillMatches
            ? state.orders
                .map((e) => e.id == data.id ? data : e)
                .toList(growable: false)
            : state.orders.where((e) => e.id != data.id).toList(growable: false);
        final shouldRefetchNextBatch = updatedList.isEmpty && state.hasMore;
        emit(
          state.copyWith(
            status: updatedList.isEmpty && !shouldRefetchNextBatch
                ? OwnerCancellationsStatus.empty
                : OwnerCancellationsStatus.populated,
            orders: updatedList,
            total: !stillMatches && state.total > 0
                ? state.total - 1
                : state.total,
            clearBusyOrderId: true,
            actionMessage: successMessage,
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

  bool _matchesActiveTab(OrderSummary order) {
    switch (state.activeTab) {
      case OwnerCancellationTab.pending:
        return order.status == 'cancel_requested';
      case OwnerCancellationTab.approvedRefundPending:
        return order.status == 'cancelled' &&
            order.paymentStatus == 'paid' &&
            order.refundStatus == 'pending';
      case OwnerCancellationTab.refundCompleted:
        return order.status == 'cancelled' &&
            order.paymentStatus == 'paid' &&
            order.refundStatus == 'completed';
      case OwnerCancellationTab.all:
        return order.status == 'cancel_requested' ||
            (order.status == 'cancelled' &&
                order.paymentStatus == 'paid' &&
                (order.refundStatus == 'pending' ||
                    order.refundStatus == 'completed'));
    }
  }

  void clearFeedback() {
    emit(state.copyWith(clearActionError: true, clearActionMessage: true));
  }
}
