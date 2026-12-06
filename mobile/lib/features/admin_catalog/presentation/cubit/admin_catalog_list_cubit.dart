import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_paginated_products.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_state.dart';

class AdminCatalogListCubit extends Cubit<AdminCatalogListState> {
  AdminCatalogListCubit(this._repository) : super(const AdminCatalogListState());

  final AdminCatalogRepository _repository;
  int _loadSeq = 0;

  Future<void> loadProducts() async {
    if (isClosed) {
      return;
    }
    final seq = ++_loadSeq;
    emit(state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      clearLoadFailure: true,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final query = state.search.trim();
    final result = await _repository.listProducts(
      page: 1,
      perPage: 20,
      search: query.isEmpty ? null : query,
      status: state.status,
      lowStock: state.lowStockOnly,
    );
    if (isClosed || seq != _loadSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminPaginatedProducts>(:final data):
        emit(state.copyWith(
          isLoading: false,
          products: data.items,
          page: data.page,
          total: data.total,
          totalPages: data.totalPages,
        ));
      case ApiError<AdminPaginatedProducts>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> loadMore() async {
    if (isClosed || state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final seq = _loadSeq;
    emit(
      state.copyWith(
        isLoadingMore: true,
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );

    final query = state.search.trim();
    final result = await _repository.listProducts(
      page: state.page + 1,
      perPage: 20,
      search: query.isEmpty ? null : query,
      status: state.status,
      lowStock: state.lowStockOnly,
    );
    if (isClosed || seq != _loadSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminPaginatedProducts>(:final data):
        emit(state.copyWith(
          isLoadingMore: false,
          products: [...state.products, ...data.items],
          page: data.page,
          total: data.total,
          totalPages: data.totalPages,
        ));
      case ApiError<AdminPaginatedProducts>(:final failure):
        emit(state.copyWith(isLoadingMore: false, mutationFailure: failure));
    }
  }

  Future<void> setSearch(String query) async {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(search: query));
    await loadProducts();
  }

  Future<void> setStatusFilter(String status) async {
    if (isClosed || state.status == status) {
      return;
    }
    emit(state.copyWith(status: status));
    await loadProducts();
  }

  Future<void> toggleLowStock() async {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(lowStockOnly: !state.lowStockOnly));
    await loadProducts();
  }

  Future<void> resetFilters() async {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(search: '', status: 'all', lowStockOnly: false));
    await loadProducts();
  }

  void clearMutationFeedback() {
    if (isClosed) {
      return;
    }
    if (state.mutationFailure == null && state.mutationNotice == null) {
      return;
    }
    emit(
      state.copyWith(
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );
  }

  Future<void> updateStock(int productId, int newStock) async {
    if (isClosed || state.mutatingProductId != null) {
      return;
    }
    emit(state.copyWith(
      mutatingProductId: productId,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.updateProductStock(productId, newStock);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProduct>(:final data):
        final updatedList = state.lowStockOnly && !data.isLowStock
            ? state.products.where((p) => p.id != productId).toList(growable: false)
            : _replaceProduct(data);
        emit(state.copyWith(
          products: updatedList,
          clearMutatingProductId: true,
          mutationNotice: 'Stok "${data.name}" diperbarui menjadi ${data.stock}.',
        ));
      case ApiError<AdminProduct>(:final failure):
        emit(state.copyWith(
          clearMutatingProductId: true,
          mutationFailure: failure,
        ));
    }
  }

  Future<void> archiveProduct(int productId) async {
    if (isClosed || state.mutatingProductId != null) {
      return;
    }
    emit(state.copyWith(
      mutatingProductId: productId,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.archiveProduct(productId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProduct>(:final data):
        final shouldRemove = state.status == 'active' ||
            state.status == 'inactive' ||
            (state.lowStockOnly && state.status != 'archived');
        final updatedList = shouldRemove
            ? state.products.where((p) => p.id != productId).toList(growable: false)
            : _replaceProduct(data);
        emit(state.copyWith(
          products: updatedList,
          clearMutatingProductId: true,
          mutationNotice: 'Produk "${data.name}" berhasil diarsipkan.',
        ));
      case ApiError<AdminProduct>(:final failure):
        emit(state.copyWith(
          clearMutatingProductId: true,
          mutationFailure: failure,
        ));
    }
  }

  Future<void> restoreProduct(int productId) async {
    if (isClosed || state.mutatingProductId != null) {
      return;
    }
    emit(state.copyWith(
      mutatingProductId: productId,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.restoreProduct(productId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProduct>(:final data):
        final updatedList = state.status == 'archived'
            ? state.products.where((p) => p.id != productId).toList(growable: false)
            : _replaceProduct(data);
        emit(state.copyWith(
          products: updatedList,
          clearMutatingProductId: true,
          mutationNotice: 'Produk "${data.name}" berhasil dipulihkan.',
        ));
      case ApiError<AdminProduct>(:final failure):
        emit(state.copyWith(
          clearMutatingProductId: true,
          mutationFailure: failure,
        ));
    }
  }

  List<AdminProduct> _replaceProduct(AdminProduct updated) {
    return state.products
        .map((p) => p.id == updated.id ? updated : p)
        .toList(growable: false);
  }
}
