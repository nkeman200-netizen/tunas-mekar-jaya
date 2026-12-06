import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';

class AdminStaffState extends Equatable {
  const AdminStaffState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.loadFailure,
    this.staffList = const [],
    this.page = 1,
    this.total = 0,
    this.totalPages = 1,
    this.statusFilter = 'all',
    this.search = '',
    this.mutatingStaffId,
    this.isCreating = false,
    this.mutationFailure,
    this.mutationNotice,
  });

  final bool isLoading;
  final bool isLoadingMore;
  final AppFailure? loadFailure;
  final List<AdminStaffUser> staffList;
  final int page;
  final int total;
  final int totalPages;
  final String statusFilter;
  final String search;
  final int? mutatingStaffId;
  final bool isCreating;
  final AppFailure? mutationFailure;
  final String? mutationNotice;

  bool get hasMore => page < totalPages;
  bool get isBusy => isCreating || mutatingStaffId != null;

  AdminStaffState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    List<AdminStaffUser>? staffList,
    int? page,
    int? total,
    int? totalPages,
    String? statusFilter,
    String? search,
    int? mutatingStaffId,
    bool clearMutatingStaffId = false,
    bool? isCreating,
    AppFailure? mutationFailure,
    bool clearMutationFailure = false,
    String? mutationNotice,
    bool clearMutationNotice = false,
  }) {
    return AdminStaffState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      staffList: staffList ?? this.staffList,
      page: page ?? this.page,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      statusFilter: statusFilter ?? this.statusFilter,
      search: search ?? this.search,
      mutatingStaffId: clearMutatingStaffId
          ? null
          : (mutatingStaffId ?? this.mutatingStaffId),
      isCreating: isCreating ?? this.isCreating,
      mutationFailure: clearMutationFailure
          ? null
          : (mutationFailure ?? this.mutationFailure),
      mutationNotice: clearMutationNotice
          ? null
          : (mutationNotice ?? this.mutationNotice),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isLoadingMore,
        loadFailure,
        staffList,
        page,
        total,
        totalPages,
        statusFilter,
        search,
        mutatingStaffId,
        isCreating,
        mutationFailure,
        mutationNotice,
      ];
}
