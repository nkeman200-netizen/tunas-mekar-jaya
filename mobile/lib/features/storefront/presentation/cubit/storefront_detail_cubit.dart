import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

class StorefrontDetailState extends Equatable {
  const StorefrontDetailState({
    this.isLoading = false,
    this.loadFailure,
    this.detail,
    this.isTogglingFavorite = false,
    this.actionNotice,
    this.actionFailure,
  });

  final bool isLoading;
  final AppFailure? loadFailure;
  final StorefrontProductDetail? detail;
  final bool isTogglingFavorite;
  final String? actionNotice;
  final AppFailure? actionFailure;

  StorefrontDetailState copyWith({
    bool? isLoading,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    StorefrontProductDetail? detail,
    bool? isTogglingFavorite,
    String? actionNotice,
    bool clearActionNotice = false,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
  }) {
    return StorefrontDetailState(
      isLoading: isLoading ?? this.isLoading,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      detail: detail ?? this.detail,
      isTogglingFavorite: isTogglingFavorite ?? this.isTogglingFavorite,
      actionNotice:
          clearActionNotice ? null : (actionNotice ?? this.actionNotice),
      actionFailure:
          clearActionFailure ? null : (actionFailure ?? this.actionFailure),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        loadFailure,
        detail,
        isTogglingFavorite,
        actionNotice,
        actionFailure,
      ];
}

class StorefrontDetailCubit extends Cubit<StorefrontDetailState> {
  StorefrontDetailCubit(this._repository) : super(const StorefrontDetailState());

  final StorefrontRepository _repository;

  Future<void> loadDetail(String idOrSlug) async {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: true,
        clearLoadFailure: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final res = await _repository.getProductDetail(idOrSlug);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<StorefrontProductDetail>(:final data):
        emit(state.copyWith(isLoading: false, detail: data));
      case ApiError<StorefrontProductDetail>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> toggleFavorite() async {
    final current = state.detail;
    if (isClosed || current == null || state.isTogglingFavorite) return;

    final wasFav = current.product.isFavorited;
    emit(
      state.copyWith(
        isTogglingFavorite: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final res = wasFav
        ? await _repository.removeFavorite(current.product.id)
        : await _repository.addFavorite(current.product.id);
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<bool>(:final data):
        final nextCount = data
            ? current.favoriteCount + (wasFav ? 0 : 1)
            : (current.favoriteCount > 0 ? current.favoriteCount - 1 : 0);
        emit(
          state.copyWith(
            isTogglingFavorite: false,
            detail: current.copyWith(
              product: current.product.copyWith(isFavorited: data),
              favoriteCount: nextCount,
            ),
            actionNotice: data
                ? 'Produk ditambahkan ke Favorit.'
                : 'Produk dihapus dari Favorit.',
          ),
        );
      case ApiError<bool>(:final failure):
        emit(
          state.copyWith(
            isTogglingFavorite: false,
            actionFailure: failure,
            clearActionNotice: true,
          ),
        );
    }
  }

  void clearActionFeedback() {
    if (isClosed || (state.actionNotice == null && state.actionFailure == null)) {
      return;
    }
    emit(state.copyWith(clearActionNotice: true, clearActionFailure: true));
  }
}
