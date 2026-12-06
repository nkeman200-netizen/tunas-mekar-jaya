import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_state.dart';

class AdminStaffCubit extends Cubit<AdminStaffState> {
  AdminStaffCubit(this._repository) : super(const AdminStaffState());

  final AdminOpsRepository _repository;
  int _loadSeq = 0;

  Future<void> loadStaff() async {
    if (isClosed) {
      return;
    }
    final seq = ++_loadSeq;
    emit(
      state.copyWith(
        isLoading: true,
        isLoadingMore: false,
        clearLoadFailure: true,
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );

    final query = state.search.trim();
    final result = await _repository.listStaff(
      page: 1,
      perPage: 20,
      status: state.statusFilter,
      search: query.isEmpty ? null : query,
    );
    if (isClosed || seq != _loadSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminPaginatedStaff>(:final data):
        emit(
          state.copyWith(
            isLoading: false,
            staffList: data.items,
            page: data.page,
            total: data.total,
            totalPages: data.totalPages,
          ),
        );
      case ApiError<AdminPaginatedStaff>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> setSearch(String query) async {
    if (isClosed) return;
    emit(state.copyWith(search: query));
    await loadStaff();
  }

  Future<void> setStatusFilter(String status) async {
    if (isClosed || state.statusFilter == status) return;
    emit(state.copyWith(statusFilter: status));
    await loadStaff();
  }

  Future<void> resetFilters() async {
    if (isClosed) return;
    emit(state.copyWith(search: '', statusFilter: 'all'));
    await loadStaff();
  }

  Future<bool> createStaff({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) async {
    if (isClosed || state.isBusy) return false;
    emit(
      state.copyWith(
        isCreating: true,
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );

    final result = await _repository.createStaff(
      name: name,
      email: email,
      phone: phone,
      password: password,
    );
    if (isClosed) return false;

    switch (result) {
      case ApiSuccess<AdminStaffUser>(:final data):
        final inserted = state.statusFilter != 'inactive';
        final updated = inserted ? [data, ...state.staffList] : state.staffList;
        emit(
          state.copyWith(
            isCreating: false,
            staffList: updated,
            total: inserted ? state.total + 1 : state.total,
            mutationNotice: 'Akun karyawan "${data.name}" berhasil dibuat.',
          ),
        );
        return true;
      case ApiError<AdminStaffUser>(:final failure):
        emit(
          state.copyWith(
            isCreating: false,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
        return false;
    }
  }

  Future<bool> updateStaff(
    int id, {
    required String name,
    String? phone,
    required bool isActive,
    String? password,
  }) async {
    if (isClosed || state.isBusy) return false;
    emit(
      state.copyWith(
        mutatingStaffId: id,
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );

    final result = await _repository.updateStaff(
      id,
      name: name,
      phone: phone,
      isActive: isActive,
      password: password,
    );
    if (isClosed) return false;

    switch (result) {
      case ApiSuccess<AdminStaffUser>(:final data):
        final nextList = _applyUpdateToList(data);
        final removed = nextList.length < state.staffList.length;
        emit(
          state.copyWith(
            staffList: nextList,
            total: removed ? (state.total > 0 ? state.total - 1 : 0) : state.total,
            clearMutatingStaffId: true,
            mutationNotice: 'Data karyawan "${data.name}" berhasil diperbarui.',
          ),
        );
        return true;
      case ApiError<AdminStaffUser>(:final failure):
        emit(
          state.copyWith(
            clearMutatingStaffId: true,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
        return false;
    }
  }

  Future<void> toggleStaffStatus(AdminStaffUser staff) async {
    if (isClosed || state.isBusy) return;
    final nextActive = !staff.isActive;
    emit(
      state.copyWith(
        mutatingStaffId: staff.id,
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );

    final result = await _repository.updateStaffStatus(
      staff.id,
      isActive: nextActive,
    );
    if (isClosed) return;

    switch (result) {
      case ApiSuccess<AdminStaffUser>(:final data):
        final nextList = _applyUpdateToList(data);
        final removed = nextList.length < state.staffList.length;
        emit(
          state.copyWith(
            staffList: nextList,
            total: removed ? (state.total > 0 ? state.total - 1 : 0) : state.total,
            clearMutatingStaffId: true,
            mutationNotice: nextActive
                ? 'Akun "${data.name}" berhasil diaktifkan kembali.'
                : 'Akun "${data.name}" dinonaktifkan & sesi langsung dicabut.',
          ),
        );
      case ApiError<AdminStaffUser>(:final failure):
        emit(
          state.copyWith(
            clearMutatingStaffId: true,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
    }
  }

  void clearMutationFeedback() {
    if (isClosed ||
        (state.mutationFailure == null && state.mutationNotice == null)) {
      return;
    }
    emit(
      state.copyWith(
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );
  }

  List<AdminStaffUser> _applyUpdateToList(AdminStaffUser updated) {
    final matchesFilter = state.statusFilter == 'all' ||
        (state.statusFilter == 'active' && updated.isActive) ||
        (state.statusFilter == 'inactive' && !updated.isActive);
    if (!matchesFilter) {
      return state.staffList
          .where((item) => item.id != updated.id)
          .toList(growable: false);
    }
    return state.staffList
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
  }
}
