import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

class StorefrontExploreState extends Equatable {
  const StorefrontExploreState({
    this.isLoading = false,
    this.loadFailure,
    this.products = const [],
    this.categories = const [],
    this.popularKeywords = const [],
    this.growingMediumOptions = const [],
    this.recentSearches = const [],
    this.query = const StorefrontFilterQuery(),
    this.total = 0,
  });

  final bool isLoading;
  final AppFailure? loadFailure;
  final List<StorefrontProduct> products;
  final List<StorefrontCategory> categories;
  final List<String> popularKeywords;
  final List<String> growingMediumOptions;
  final List<String> recentSearches;
  final StorefrontFilterQuery query;
  final int total;

  StorefrontExploreState copyWith({
    bool? isLoading,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    List<StorefrontProduct>? products,
    List<StorefrontCategory>? categories,
    List<String>? popularKeywords,
    List<String>? growingMediumOptions,
    List<String>? recentSearches,
    StorefrontFilterQuery? query,
    int? total,
  }) {
    return StorefrontExploreState(
      isLoading: isLoading ?? this.isLoading,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      products: products ?? this.products,
      categories: categories ?? this.categories,
      popularKeywords: popularKeywords ?? this.popularKeywords,
      growingMediumOptions: growingMediumOptions ?? this.growingMediumOptions,
      recentSearches: recentSearches ?? this.recentSearches,
      query: query ?? this.query,
      total: total ?? this.total,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        loadFailure,
        products,
        categories,
        popularKeywords,
        growingMediumOptions,
        recentSearches,
        query,
        total,
      ];
}

class StorefrontExploreCubit extends Cubit<StorefrontExploreState> {
  StorefrontExploreCubit(
    this._repository, {
    StorefrontFilterQuery initialQuery = const StorefrontFilterQuery(),
  }) : super(StorefrontExploreState(query: initialQuery));

  final StorefrontRepository _repository;
  int _seq = 0;

  Future<void> initialize() async {
    if (isClosed) return;
    emit(state.copyWith(isLoading: true, clearLoadFailure: true));

    final hlFuture = _repository.getHighlights();
    final prodFuture = _repository.listProducts(state.query);
    final hlRes = await hlFuture;
    final prodRes = await prodFuture;
    if (isClosed) return;

    var nextState = state;
    if (hlRes is ApiSuccess<StorefrontHighlights>) {
      nextState = nextState.copyWith(
        categories: hlRes.data.categories,
        popularKeywords: hlRes.data.popularKeywords,
        growingMediumOptions: hlRes.data.growingMediumOptions,
      );
    }

    switch (prodRes) {
      case ApiSuccess<StorefrontPaginatedProducts>(:final data):
        emit(
          nextState.copyWith(
            isLoading: false,
            products: data.items,
            total: data.total,
          ),
        );
      case ApiError<StorefrontPaginatedProducts>(:final failure):
        emit(nextState.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> search(String keyword) async {
    final trimmed = keyword.trim();
    final updatedHistory = trimmed.isEmpty
        ? state.recentSearches
        : [
            trimmed,
            ...state.recentSearches.where(
              (e) => e.toLowerCase() != trimmed.toLowerCase(),
            ),
          ].take(6).toList(growable: false);

    emit(
      state.copyWith(
        recentSearches: updatedHistory,
        query: state.query.copyWith(search: trimmed),
      ),
    );
    await _reloadProducts();
  }

  Future<void> setSort(String sort) async {
    if (state.query.sort == sort) return;
    emit(state.copyWith(query: state.query.copyWith(sort: sort)));
    await _reloadProducts();
  }

  Future<void> applyFilters({
    int? categoryId,
    String? growingMedium,
    int? minPrice,
    int? maxPrice,
  }) async {
    emit(
      state.copyWith(
        query: StorefrontFilterQuery(
          search: state.query.search,
          sort: state.query.sort,
          categoryId: categoryId,
          growingMedium: growingMedium,
          minPrice: minPrice,
          maxPrice: maxPrice,
        ),
      ),
    );
    await _reloadProducts();
  }

  Future<void> resetAll() async {
    emit(state.copyWith(query: const StorefrontFilterQuery()));
    await _reloadProducts();
  }

  Future<void> _reloadProducts() async {
    if (isClosed) return;
    final seq = ++_seq;
    emit(state.copyWith(isLoading: true, clearLoadFailure: true));

    final res = await _repository.listProducts(state.query);
    if (isClosed || seq != _seq) return;

    switch (res) {
      case ApiSuccess<StorefrontPaginatedProducts>(:final data):
        emit(
          state.copyWith(
            isLoading: false,
            products: data.items,
            total: data.total,
          ),
        );
      case ApiError<StorefrontPaginatedProducts>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }
}
