import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';

enum AdminReviewsStatus { initial, loading, populated, error }

class AdminReviewsState extends Equatable {
  const AdminReviewsState({
    this.status = AdminReviewsStatus.initial,
    this.items = const [],
    this.page = 1,
    this.perPage = 20,
    this.total = 0,
    this.totalPages = 0,
    this.visibilityFilter = AdminReviewVisibilityFilter.all,
    this.searchQuery = '',
    this.isLoadingMore = false,
    this.moderatingIds = const {},
    this.loadFailure,
    this.actionFailure,
    this.actionNotice,
  });

  final AdminReviewsStatus status;
  final List<AdminReviewItem> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;
  final AdminReviewVisibilityFilter visibilityFilter;
  final String searchQuery;
  final bool isLoadingMore;
  final Set<int> moderatingIds;
  final AppFailure? loadFailure;
  final AppFailure? actionFailure;
  final String? actionNotice;

  bool get hasMore => page < totalPages;

  AdminReviewsState copyWith({
    AdminReviewsStatus? status,
    List<AdminReviewItem>? items,
    int? page,
    int? perPage,
    int? total,
    int? totalPages,
    AdminReviewVisibilityFilter? visibilityFilter,
    String? searchQuery,
    bool? isLoadingMore,
    Set<int>? moderatingIds,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
    String? actionNotice,
    bool clearActionNotice = false,
  }) {
    return AdminReviewsState(
      status: status ?? this.status,
      items: items ?? this.items,
      page: page ?? this.page,
      perPage: perPage ?? this.perPage,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      visibilityFilter: visibilityFilter ?? this.visibilityFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      moderatingIds: moderatingIds ?? this.moderatingIds,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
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
        page,
        perPage,
        total,
        totalPages,
        visibilityFilter,
        searchQuery,
        isLoadingMore,
        moderatingIds,
        loadFailure,
        actionFailure,
        actionNotice,
      ];
}

class AdminReviewsCubit extends Cubit<AdminReviewsState> {
  AdminReviewsCubit({
    required this.repository,
    AdminReviewVisibilityFilter initialFilter = AdminReviewVisibilityFilter.all,
    this.perPage = 20,
  }) : super(AdminReviewsState(
          visibilityFilter: initialFilter,
          perPage: perPage,
        ));

  final ReviewsRepository repository;
  final int perPage;
  int _reqSeq = 0;

  String? _normalizedQuery(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
  }

  Future<void> loadReviews({bool showLoading = true}) async {
    final seq = ++_reqSeq;
    emit(
      state.copyWith(
        status: showLoading || state.items.isEmpty
            ? AdminReviewsStatus.loading
            : AdminReviewsStatus.populated,
        isLoadingMore: false,
        clearLoadFailure: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final res = await repository.getAdminReviews(
      page: 1,
      perPage: perPage,
      visibility: state.visibilityFilter,
      query: _normalizedQuery(state.searchQuery),
    );
    if (isClosed || seq != _reqSeq) return;

    switch (res) {
      case ApiSuccess<PaginatedReviewsResult<AdminReviewItem>>(:final data):
        emit(
          state.copyWith(
            status: AdminReviewsStatus.populated,
            items: data.items,
            page: data.page,
            perPage: data.perPage,
            total: data.total,
            totalPages: data.totalPages,
          ),
        );
      case ApiError<PaginatedReviewsResult<AdminReviewItem>>(:final failure):
        emit(
          state.copyWith(
            status: state.items.isEmpty
                ? AdminReviewsStatus.error
                : AdminReviewsStatus.populated,
            loadFailure: failure,
          ),
        );
    }
  }

  Future<void> setVisibilityFilter(AdminReviewVisibilityFilter filter) async {
    if (filter == state.visibilityFilter) return;
    emit(
      state.copyWith(
        visibilityFilter: filter,
        items: const [],
        page: 1,
        total: 0,
        totalPages: 0,
      ),
    );
    await loadReviews();
  }

  Future<void> setSearchQuery(String query) async {
    final capped = _normalizedQuery(query) ?? '';
    if (capped == state.searchQuery &&
        state.status == AdminReviewsStatus.populated) {
      return;
    }
    emit(
      state.copyWith(
        searchQuery: capped,
        items: const [],
        page: 1,
        total: 0,
        totalPages: 0,
      ),
    );
    await loadReviews();
  }

  Future<void> loadMore() async {
    if (isClosed || state.isLoadingMore || !state.hasMore) return;
    final seq = _reqSeq;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true));

    final res = await repository.getAdminReviews(
      page: nextPage,
      perPage: perPage,
      visibility: state.visibilityFilter,
      query: _normalizedQuery(state.searchQuery),
    );
    if (isClosed || seq != _reqSeq) return;

    switch (res) {
      case ApiSuccess<PaginatedReviewsResult<AdminReviewItem>>(:final data):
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
      case ApiError<PaginatedReviewsResult<AdminReviewItem>>(:final failure):
        emit(state.copyWith(isLoadingMore: false, actionFailure: failure));
    }
  }

  Future<bool> moderateVisibility({
    required int reviewId,
    required bool isHidden,
    String? hiddenReason,
  }) async {
    if (isClosed || state.moderatingIds.contains(reviewId)) return false;
    final reqSeqAtStart = _reqSeq;

    emit(
      state.copyWith(
        moderatingIds: {...state.moderatingIds, reviewId},
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );

    final res = await repository.moderateReviewVisibility(
      reviewId: reviewId,
      isHidden: isHidden,
      hiddenReason: hiddenReason,
    );
    if (isClosed) return false;

    final nextMod = Set<int>.from(state.moderatingIds)..remove(reviewId);
    switch (res) {
      case ApiSuccess<AdminReviewItem>(:final data):
        final notice = data.isHidden
            ? 'Ulasan disembunyikan dari etalase.'
            : 'Ulasan ditampilkan kembali di etalase.';
        if (reqSeqAtStart != _reqSeq) {
          emit(state.copyWith(moderatingIds: nextMod, actionNotice: notice));
          return true;
        }
        final filterMismatch =
            (state.visibilityFilter == AdminReviewVisibilityFilter.visible &&
                    data.isHidden) ||
                (state.visibilityFilter == AdminReviewVisibilityFilter.hidden &&
                    !data.isHidden);
        final nextItems = filterMismatch
            ? state.items.where((e) => e.id != reviewId).toList(growable: false)
            : state.items
                .map((e) => e.id == reviewId ? data : e)
                .toList(growable: false);
        final nextTotal = filterMismatch && state.total > 0
            ? state.total - 1
            : state.total;
        emit(
          state.copyWith(
            moderatingIds: nextMod,
            items: nextItems,
            total: nextTotal,
            actionNotice: notice,
          ),
        );
        return true;
      case ApiError<AdminReviewItem>(:final failure):
        emit(
          state.copyWith(
            moderatingIds: nextMod,
            actionFailure: failure,
          ),
        );
        return false;
    }
  }

  void clearFeedback() {
    if (isClosed) return;
    emit(
      state.copyWith(
        clearLoadFailure: true,
        clearActionFailure: true,
        clearActionNotice: true,
      ),
    );
  }
}
