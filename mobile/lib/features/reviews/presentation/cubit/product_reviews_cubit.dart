import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';

enum ProductReviewsStatus { initial, loading, populated, error }

class ProductReviewsState extends Equatable {
  const ProductReviewsState({
    this.status = ProductReviewsStatus.initial,
    this.items = const [],
    this.page = 1,
    this.perPage = 15,
    this.total = 0,
    this.totalPages = 0,
    this.ratingFilter,
    this.withPhotosOnly = false,
    this.isLoadingMore = false,
    this.loadFailure,
    this.loadMoreFailure,
  });

  final ProductReviewsStatus status;
  final List<PublicReviewItem> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;
  final int? ratingFilter;
  final bool withPhotosOnly;
  final bool isLoadingMore;
  final AppFailure? loadFailure;
  final AppFailure? loadMoreFailure;

  bool get hasMore => page < totalPages;

  ProductReviewsState copyWith({
    ProductReviewsStatus? status,
    List<PublicReviewItem>? items,
    int? page,
    int? perPage,
    int? total,
    int? totalPages,
    int? ratingFilter,
    bool clearRatingFilter = false,
    bool? withPhotosOnly,
    bool? isLoadingMore,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    AppFailure? loadMoreFailure,
    bool clearLoadMoreFailure = false,
  }) {
    return ProductReviewsState(
      status: status ?? this.status,
      items: items ?? this.items,
      page: page ?? this.page,
      perPage: perPage ?? this.perPage,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      ratingFilter:
          clearRatingFilter ? null : (ratingFilter ?? this.ratingFilter),
      withPhotosOnly: withPhotosOnly ?? this.withPhotosOnly,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      loadMoreFailure: clearLoadMoreFailure
          ? null
          : (loadMoreFailure ?? this.loadMoreFailure),
    );
  }

  @override
  List<Object?> get props => [
        status,
        items,
        page,
        perPage,
        total,
        totalPages,
        ratingFilter,
        withPhotosOnly,
        isLoadingMore,
        loadFailure,
        loadMoreFailure,
      ];
}

class ProductReviewsCubit extends Cubit<ProductReviewsState> {
  ProductReviewsCubit({
    required this.repository,
    required this.idOrSlug,
    this.perPage = 15,
  }) : super(ProductReviewsState(perPage: perPage));

  final ReviewsRepository repository;
  final String idOrSlug;
  final int perPage;
  int _reqSeq = 0;

  Future<void> loadReviews({bool showLoading = true}) async {
    final seq = ++_reqSeq;
    emit(
      state.copyWith(
        status: showLoading || state.items.isEmpty
            ? ProductReviewsStatus.loading
            : ProductReviewsStatus.populated,
        isLoadingMore: false,
        clearLoadFailure: true,
        clearLoadMoreFailure: true,
      ),
    );

    final res = await repository.getProductReviews(
      idOrSlug: idOrSlug,
      page: 1,
      perPage: perPage,
      rating: state.ratingFilter,
      withPhotos: state.withPhotosOnly,
    );
    if (isClosed || seq != _reqSeq) return;

    switch (res) {
      case ApiSuccess<PaginatedReviewsResult<PublicReviewItem>>(:final data):
        emit(
          state.copyWith(
            status: ProductReviewsStatus.populated,
            items: data.items,
            page: data.page,
            perPage: data.perPage,
            total: data.total,
            totalPages: data.totalPages,
          ),
        );
      case ApiError<PaginatedReviewsResult<PublicReviewItem>>(:final failure):
        emit(
          state.copyWith(
            status: state.items.isEmpty
                ? ProductReviewsStatus.error
                : ProductReviewsStatus.populated,
            loadFailure: failure,
          ),
        );
    }
  }

  Future<void> setRatingFilter(int? rating) async {
    if (rating == state.ratingFilter) {
      return;
    }
    emit(
      state.copyWith(
        ratingFilter: rating,
        clearRatingFilter: rating == null,
        items: const [],
        page: 1,
        total: 0,
        totalPages: 0,
      ),
    );
    await loadReviews();
  }

  Future<void> setWithPhotosOnly(bool value) async {
    if (value == state.withPhotosOnly) {
      return;
    }
    emit(
      state.copyWith(
        withPhotosOnly: value,
        items: const [],
        page: 1,
        total: 0,
        totalPages: 0,
      ),
    );
    await loadReviews();
  }

  Future<void> resetFilters() async {
    emit(
      state.copyWith(
        clearRatingFilter: true,
        withPhotosOnly: false,
        items: const [],
        page: 1,
        total: 0,
        totalPages: 0,
      ),
    );
    await loadReviews();
  }

  void clearLoadFailure() {
    if (isClosed) return;
    emit(state.copyWith(clearLoadFailure: true));
  }

  Future<void> loadMore() async {
    if (isClosed || state.isLoadingMore || !state.hasMore) return;
    final seq = _reqSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearLoadMoreFailure: true));

    final res = await repository.getProductReviews(
      idOrSlug: idOrSlug,
      page: nextPage,
      perPage: perPage,
      rating: state.ratingFilter,
      withPhotos: state.withPhotosOnly,
    );
    if (isClosed || seq != _reqSeq) return;

    switch (res) {
      case ApiSuccess<PaginatedReviewsResult<PublicReviewItem>>(:final data):
        final existingIds = state.items.map((e) => e.id).toSet();
        final merged = [
          ...state.items,
          ...data.items.where((item) => !existingIds.contains(item.id)),
        ];
        emit(
          state.copyWith(
            isLoadingMore: false,
            items: merged,
            page: data.page,
            perPage: data.perPage,
            total: data.total,
            totalPages: data.totalPages,
          ),
        );
      case ApiError<PaginatedReviewsResult<PublicReviewItem>>(:final failure):
        emit(state.copyWith(isLoadingMore: false, loadMoreFailure: failure));
    }
  }
}
