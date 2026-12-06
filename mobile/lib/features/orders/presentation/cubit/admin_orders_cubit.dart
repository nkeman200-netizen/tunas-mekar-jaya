import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';

class AdminOrdersCubit extends Cubit<AdminOrdersState> {
  AdminOrdersCubit(this._repository, {this.perPage = 20})
      : super(const AdminOrdersState());

  final OrdersRepository _repository;
  final int perPage;
  int _requestSeq = 0;

  Future<void> loadOrders() async {
    await _fetchPage(
      tab: state.activeTab,
      query: state.searchQuery,
      showLoading: true,
    );
  }

  Future<void> refresh() async {
    await _fetchPage(
      tab: state.activeTab,
      query: state.searchQuery,
      showLoading: false,
    );
  }

  Future<void> selectTab(AdminOrderTab tab) async {
    await _fetchPage(tab: tab, query: state.searchQuery, showLoading: true);
  }

  Future<void> search(String query) async {
    final trimmed = query.trim();
    final safeQuery = trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
    await _fetchPage(tab: state.activeTab, query: safeQuery, showLoading: true);
  }

  Future<void> resetFilters() async {
    await _fetchPage(tab: AdminOrderTab.all, query: '', showLoading: true);
  }

  Future<void> _fetchPage({
    required AdminOrderTab tab,
    required String query,
    required bool showLoading,
  }) async {
    final seq = ++_requestSeq;
    emit(
      state.copyWith(
        activeTab: tab,
        searchQuery: query,
        status: showLoading ? AdminOrdersStatus.loading : state.status,
        isLoadingMore: false,
        clearFailure: true,
        clearActionError: true,
      ),
    );

    final result = await _repository.fetchAdminOrders(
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
                ? AdminOrdersStatus.empty
                : AdminOrdersStatus.populated,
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
            status: AdminOrdersStatus.error,
            failure: failure,
            isLoadingMore: false,
          ),
        );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore ||
        !state.hasMore ||
        state.status != AdminOrdersStatus.populated) {
      return;
    }

    final seq = _requestSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearActionError: true));

    final result = await _repository.fetchAdminOrders(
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

  void clearFeedback() {
    emit(state.copyWith(clearActionError: true));
  }
}
