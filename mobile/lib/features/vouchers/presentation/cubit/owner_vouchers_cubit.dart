import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';

enum OwnerVouchersStatus { initial, loading, loaded, error }

class OwnerVouchersState extends Equatable {
  const OwnerVouchersState({
    this.status = OwnerVouchersStatus.initial,
    this.items = const [],
    this.filter = OwnerVoucherFilter.all,
    this.searchQuery = '',
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.isLoadingMore = false,
    this.loadFailure,
    this.togglingIds = const <int>{},
    this.actionFailure,
    this.actionNotice,
  });

  final OwnerVouchersStatus status;
  final List<OwnerVoucher> items;
  final OwnerVoucherFilter filter;
  final String searchQuery;
  final int page;
  final int totalPages;
  final int total;
  final bool isLoadingMore;
  final AppFailure? loadFailure;
  final Set<int> togglingIds;
  final AppFailure? actionFailure;
  final String? actionNotice;

  bool get hasMore => page < totalPages;

  OwnerVouchersState copyWith({
    OwnerVouchersStatus? status,
    List<OwnerVoucher>? items,
    OwnerVoucherFilter? filter,
    String? searchQuery,
    int? page,
    int? totalPages,
    int? total,
    bool? isLoadingMore,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    Set<int>? togglingIds,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
    String? actionNotice,
    bool clearActionNotice = false,
  }) {
    return OwnerVouchersState(
      status: status ?? this.status,
      items: items ?? this.items,
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      total: total ?? this.total,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      togglingIds: togglingIds ?? this.togglingIds,
      actionFailure:
          clearActionFailure ? null : (actionFailure ?? this.actionFailure),
      actionNotice:
          clearActionNotice ? null : (actionNotice ?? this.actionNotice),
    );
  }

  @override
  List<Object?> get props => [
        status,
        items,
        filter,
        searchQuery,
        page,
        totalPages,
        total,
        isLoadingMore,
        loadFailure,
        togglingIds,
        actionFailure,
        actionNotice,
      ];
}

class OwnerVouchersCubit extends Cubit<OwnerVouchersState> {
  OwnerVouchersCubit({required this.repository})
      : super(const OwnerVouchersState());

  final VouchersRepository repository;
  int _reqSeq = 0;

  Future<void> loadVouchers({bool resetItems = false}) async {
    final seq = ++_reqSeq;
    emit(
      state.copyWith(
        status: OwnerVouchersStatus.loading,
        items: resetItems ? const [] : state.items,
        isLoadingMore: false,
        clearLoadFailure: true,
        clearActionFailure: true,
      ),
    );

    final result = await repository.listOwnerVouchers(
      status: state.filter,
      search: state.searchQuery,
      page: 1,
    );

    if (isClosed || seq != _reqSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: OwnerVouchersStatus.loaded,
            items: data.items,
            page: data.page,
            totalPages: data.totalPages,
            total: data.total,
            clearLoadFailure: true,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            status: state.items.isEmpty
                ? OwnerVouchersStatus.error
                : OwnerVouchersStatus.loaded,
            loadFailure: failure,
          ),
        );
    }
  }

  Future<void> setFilter(OwnerVoucherFilter filter) async {
    if (filter == state.filter && state.status != OwnerVouchersStatus.error) {
      return;
    }
    emit(state.copyWith(filter: filter));
    await loadVouchers(resetItems: true);
  }

  Future<void> setSearchQuery(String query) async {
    final normalized = query.trim();
    if (normalized == state.searchQuery &&
        state.status != OwnerVouchersStatus.error) {
      return;
    }
    emit(state.copyWith(searchQuery: normalized));
    await loadVouchers(resetItems: true);
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore ||
        !state.hasMore ||
        state.status == OwnerVouchersStatus.loading) {
      return;
    }
    final seq = _reqSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearLoadFailure: true));

    final result = await repository.listOwnerVouchers(
      status: state.filter,
      search: state.searchQuery,
      page: nextPage,
    );

    if (isClosed || seq != _reqSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            items: [...state.items, ...data.items],
            page: data.page,
            totalPages: data.totalPages,
            total: data.total,
            isLoadingMore: false,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isLoadingMore: false,
            actionFailure: failure,
          ),
        );
    }
  }

  Future<AppFailure?> createVoucher(VoucherUpsertInput input) async {
    final result = await repository.createVoucher(input);
    if (isClosed) {
      return null;
    }
    switch (result) {
      case ApiSuccess(:final data):
        final matches = _matchesFilter(data, state.filter) &&
            _matchesSearch(data, state.searchQuery);
        final nextItems = matches ? [data, ...state.items] : state.items;
        emit(
          state.copyWith(
            status: OwnerVouchersStatus.loaded,
            items: nextItems,
            total: matches ? state.total + 1 : state.total,
            clearActionFailure: true,
            actionNotice: 'Voucher ${data.code} berhasil ditambahkan.',
          ),
        );
        return null;
      case ApiError(:final failure):
        return failure;
    }
  }

  Future<AppFailure?> updateVoucher(int id, VoucherUpsertInput input) async {
    final result = await repository.updateVoucher(id: id, input: input);
    if (isClosed) {
      return null;
    }
    switch (result) {
      case ApiSuccess(:final data):
        final updatedList = _syncUpdatedItem(state.items, data);
        emit(
          state.copyWith(
            items: updatedList,
            clearActionFailure: true,
            actionNotice: 'Voucher ${data.code} berhasil diperbarui.',
          ),
        );
        return null;
      case ApiError(:final failure):
        return failure;
    }
  }

  Future<void> toggleVoucher(OwnerVoucher voucher) async {
    if (state.togglingIds.contains(voucher.id)) {
      return;
    }
    final nextToggling = <int>{...state.togglingIds, voucher.id};
    emit(
      state.copyWith(
        togglingIds: nextToggling,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final result = await repository.toggleVoucher(
      id: voucher.id,
      isActive: !voucher.isActive,
    );

    if (isClosed) {
      return;
    }

    final remaining = <int>{...state.togglingIds}..remove(voucher.id);

    switch (result) {
      case ApiSuccess(:final data):
        final nextItems = _syncUpdatedItem(state.items, data);
        emit(
          state.copyWith(
            togglingIds: remaining,
            items: nextItems,
            clearActionFailure: true,
            actionNotice: data.isActive
                ? 'Voucher ${data.code} diaktifkan.'
                : 'Voucher ${data.code} dinonaktifkan.',
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            togglingIds: remaining,
            actionFailure: failure,
          ),
        );
    }
  }

  void clearFeedback() {
    emit(
      state.copyWith(
        clearLoadFailure: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );
  }

  List<OwnerVoucher> _syncUpdatedItem(
    List<OwnerVoucher> current,
    OwnerVoucher updated,
  ) {
    final matches = _matchesFilter(updated, state.filter) &&
        _matchesSearch(updated, state.searchQuery);
    if (!matches) {
      return current.where((item) => item.id != updated.id).toList(growable: false);
    }
    final idx = current.indexWhere((item) => item.id == updated.id);
    if (idx == -1) {
      return current;
    }
    final copy = List<OwnerVoucher>.from(current);
    copy[idx] = updated;
    return copy;
  }

  bool _matchesFilter(OwnerVoucher v, OwnerVoucherFilter filter) {
    return switch (filter) {
      OwnerVoucherFilter.all => true,
      OwnerVoucherFilter.active => v.isActive && !v.isExpired,
      OwnerVoucherFilter.inactive => !v.isActive && !v.isExpired,
      OwnerVoucherFilter.expired => v.isExpired,
    };
  }

  bool _matchesSearch(OwnerVoucher v, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }
    return v.code.toLowerCase().contains(q) || v.name.toLowerCase().contains(q);
  }
}
