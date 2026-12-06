import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_state.dart';

class CartCubit extends Cubit<CartState> {
  CartCubit(this._repository) : super(const CartState());

  final CartCheckoutRepository _repository;
  int _mutationSeq = 0;

  void reset() {
    _mutationSeq++;
    emit(const CartState());
  }

  Future<void> loadCart() async {
    final seq = ++_mutationSeq;
    emit(
      state.copyWith(
        status: CartStatus.loading,
        clearLoadFailure: true,
        clearActionFailure: true,
      ),
    );

    final result = await _repository.getCart();
    if (isClosed || seq != _mutationSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final availableIds = data.items
            .where((item) => item.isAvailable)
            .map((item) => item.id)
            .toSet();
        final nextSelected = state.status == CartStatus.initial ||
                state.selectedIds.isEmpty
            ? availableIds
            : state.selectedIds.intersection(availableIds);
        emit(
          state.copyWith(
            status: CartStatus.loaded,
            cart: data,
            selectedIds: nextSelected,
            updatingItemIds: const {},
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            status: CartStatus.failure,
            loadFailure: failure,
          ),
        );
    }
  }

  Future<bool> addItem({
    required int productId,
    int quantity = 1,
  }) async {
    if (state.isAdding) {
      return false;
    }
    final seq = ++_mutationSeq;
    emit(
      state.copyWith(
        isAdding: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final result = await _repository.addItem(
      productId: productId,
      quantity: quantity,
    );
    if (isClosed) {
      return false;
    }

    if (seq != _mutationSeq) {
      emit(state.copyWith(isAdding: false));
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final availableIds = data.items
            .where((e) => e.isAvailable)
            .map((e) => e.id)
            .toSet();
        final addedItem = data.items
            .where((e) => e.productId == productId && e.isAvailable)
            .firstOrNull;
        final nextSelected = {
          ...state.selectedIds.intersection(availableIds),
          if (addedItem != null) addedItem.id,
        };
        emit(
          state.copyWith(
            status: CartStatus.loaded,
            cart: data,
            selectedIds: nextSelected,
            isAdding: false,
            actionNotice: 'Produk ditambahkan ke keranjang.',
          ),
        );
        return true;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isAdding: false,
            actionFailure: failure,
          ),
        );
        return false;
    }
  }

  Future<void> updateQuantity(int cartItemId, int quantity) async {
    if (quantity < 1 || state.updatingItemIds.contains(cartItemId)) {
      return;
    }
    final seq = ++_mutationSeq;
    emit(
      state.copyWith(
        updatingItemIds: {...state.updatingItemIds, cartItemId},
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final result = await _repository.updateItemQuantity(
      cartItemId: cartItemId,
      quantity: quantity,
    );
    if (isClosed) {
      return;
    }

    final nextPending = Set<int>.from(state.updatingItemIds)..remove(cartItemId);

    switch (result) {
      case ApiSuccess(:final data):
        final availableIds = data.items
            .where((e) => e.isAvailable)
            .map((e) => e.id)
            .toSet();
        emit(
          state.copyWith(
            status: CartStatus.loaded,
            cart: data,
            selectedIds: state.selectedIds.intersection(availableIds),
            updatingItemIds: nextPending,
          ),
        );
      case ApiError(:final failure):
        if (seq != _mutationSeq) {
          emit(state.copyWith(updatingItemIds: nextPending));
          return;
        }
        emit(
          state.copyWith(
            updatingItemIds: nextPending,
            actionFailure: failure,
          ),
        );
    }
  }

  Future<void> removeItem(int cartItemId) async {
    if (state.updatingItemIds.contains(cartItemId)) {
      return;
    }
    final seq = ++_mutationSeq;
    emit(
      state.copyWith(
        updatingItemIds: {...state.updatingItemIds, cartItemId},
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final result = await _repository.removeItem(cartItemId);
    if (isClosed) {
      return;
    }

    final nextPending = Set<int>.from(state.updatingItemIds)..remove(cartItemId);

    switch (result) {
      case ApiSuccess(:final data):
        final availableIds = data.items
            .where((e) => e.isAvailable)
            .map((e) => e.id)
            .toSet();
        emit(
          state.copyWith(
            status: CartStatus.loaded,
            cart: data,
            selectedIds: state.selectedIds.intersection(availableIds),
            updatingItemIds: nextPending,
            actionNotice: 'Item dihapus dari keranjang.',
          ),
        );
      case ApiError(:final failure):
        if (seq != _mutationSeq) {
          emit(state.copyWith(updatingItemIds: nextPending));
          return;
        }
        emit(
          state.copyWith(
            updatingItemIds: nextPending,
            actionFailure: failure,
          ),
        );
    }
  }

  void toggleItemSelection(int cartItemId) {
    final item = state.cart.items.where((e) => e.id == cartItemId).firstOrNull;
    if (item == null || !item.isAvailable) {
      return;
    }
    final next = Set<int>.from(state.selectedIds);
    if (!next.add(cartItemId)) {
      next.remove(cartItemId);
    }
    emit(state.copyWith(selectedIds: next));
  }

  void toggleSelectAll() {
    final availableIds = state.cart.items
        .where((e) => e.isAvailable)
        .map((e) => e.id)
        .toSet();
    if (availableIds.isEmpty) {
      return;
    }
    final next = state.isAllAvailableSelected ? <int>{} : availableIds;
    emit(state.copyWith(selectedIds: next));
  }

  void replaceCartSummary(
    CartSummary summary, {
    Iterable<int> selectProductIds = const [],
  }) {
    _mutationSeq++;
    final availableIds = summary.items
        .where((e) => e.isAvailable)
        .map((e) => e.id)
        .toSet();
    final productSet = selectProductIds.toSet();
    final newlyAddedIds = summary.items
        .where((e) => e.isAvailable && productSet.contains(e.productId))
        .map((e) => e.id)
        .toSet();
    final nextSelected = {
      ...state.selectedIds.intersection(availableIds),
      ...newlyAddedIds,
    };

    emit(
      state.copyWith(
        status: CartStatus.loaded,
        cart: summary,
        selectedIds: nextSelected,
        updatingItemIds: const {},
        clearLoadFailure: true,
        clearActionFailure: true,
      ),
    );
  }

  void clearFeedback() {
    emit(state.copyWith(clearActionFailure: true, clearActionNotice: true));
  }
}
