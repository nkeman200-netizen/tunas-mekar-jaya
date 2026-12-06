import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

class CustomerFavoritesState extends Equatable {
  const CustomerFavoritesState({
    this.isLoading = false,
    this.loadFailure,
    this.items = const [],
    this.removingProductId,
    this.notice,
    this.actionFailure,
  });

  final bool isLoading;
  final AppFailure? loadFailure;
  final List<StorefrontProduct> items;
  final int? removingProductId;
  final String? notice;
  final AppFailure? actionFailure;

  CustomerFavoritesState copyWith({
    bool? isLoading,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    List<StorefrontProduct>? items,
    int? removingProductId,
    bool clearRemovingProductId = false,
    String? notice,
    bool clearNotice = false,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
  }) {
    return CustomerFavoritesState(
      isLoading: isLoading ?? this.isLoading,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      items: items ?? this.items,
      removingProductId: clearRemovingProductId
          ? null
          : (removingProductId ?? this.removingProductId),
      notice: clearNotice ? null : (notice ?? this.notice),
      actionFailure:
          clearActionFailure ? null : (actionFailure ?? this.actionFailure),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        loadFailure,
        items,
        removingProductId,
        notice,
        actionFailure,
      ];
}

class CustomerFavoritesCubit extends Cubit<CustomerFavoritesState> {
  CustomerFavoritesCubit(this._repository)
      : super(const CustomerFavoritesState());

  final StorefrontRepository _repository;

  Future<void> loadFavorites() async {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: true,
        clearLoadFailure: true,
        clearNotice: true,
        clearActionFailure: true,
      ),
    );

    final res = await _repository.listFavorites();
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<StorefrontPaginatedProducts>(:final data):
        emit(state.copyWith(isLoading: false, items: data.items));
      case ApiError<StorefrontPaginatedProducts>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> removeFavorite(int productId) async {
    if (isClosed || state.removingProductId != null) return;
    emit(
      state.copyWith(
        removingProductId: productId,
        clearNotice: true,
        clearActionFailure: true,
      ),
    );

    final res = await _repository.removeFavorite(productId);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<bool>():
        emit(
          state.copyWith(
            clearRemovingProductId: true,
            items: state.items
                .where((p) => p.id != productId)
                .toList(growable: false),
            notice: 'Produk dihapus dari Favorit.',
          ),
        );
      case ApiError<bool>(:final failure):
        emit(
          state.copyWith(
            clearRemovingProductId: true,
            actionFailure: failure,
            clearNotice: true,
          ),
        );
    }
  }

  void clearFeedback() {
    if (isClosed || (state.notice == null && state.actionFailure == null)) {
      return;
    }
    emit(state.copyWith(clearNotice: true, clearActionFailure: true));
  }
}
