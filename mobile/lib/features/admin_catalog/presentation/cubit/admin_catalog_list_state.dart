import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';

class AdminCatalogListState extends Equatable {
  const AdminCatalogListState({
    this.products = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.loadFailure,
    this.mutatingProductId,
    this.mutationFailure,
    this.mutationNotice,
    this.page = 1,
    this.total = 0,
    this.totalPages = 0,
    this.search = '',
    this.status = 'all',
    this.lowStockOnly = false,
  });

  final List<AdminProduct> products;
  final bool isLoading;
  final bool isLoadingMore;
  final AppFailure? loadFailure;
  final int? mutatingProductId;
  final AppFailure? mutationFailure;
  final String? mutationNotice;
  final int page;
  final int total;
  final int totalPages;
  final String search;
  final String status;
  final bool lowStockOnly;

  bool get hasMore => page < totalPages;

  AdminCatalogListState copyWith({
    List<AdminProduct>? products,
    bool? isLoading,
    bool? isLoadingMore,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    int? mutatingProductId,
    bool clearMutatingProductId = false,
    AppFailure? mutationFailure,
    bool clearMutationFailure = false,
    String? mutationNotice,
    bool clearMutationNotice = false,
    int? page,
    int? total,
    int? totalPages,
    String? search,
    String? status,
    bool? lowStockOnly,
  }) {
    return AdminCatalogListState(
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      mutatingProductId: clearMutatingProductId
          ? null
          : (mutatingProductId ?? this.mutatingProductId),
      mutationFailure: clearMutationFailure
          ? null
          : (mutationFailure ?? this.mutationFailure),
      mutationNotice: clearMutationNotice
          ? null
          : (mutationNotice ?? this.mutationNotice),
      page: page ?? this.page,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      search: search ?? this.search,
      status: status ?? this.status,
      lowStockOnly: lowStockOnly ?? this.lowStockOnly,
    );
  }

  @override
  List<Object?> get props => [
        products,
        isLoading,
        isLoadingMore,
        loadFailure,
        mutatingProductId,
        mutationFailure,
        mutationNotice,
        page,
        total,
        totalPages,
        search,
        status,
        lowStockOnly,
      ];
}
