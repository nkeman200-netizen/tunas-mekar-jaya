import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_state.dart';

class AdminDashboardCubit extends Cubit<AdminDashboardState> {
  AdminDashboardCubit(this._repository) : super(const AdminDashboardInitial());

  final AdminOpsRepository _repository;

  Future<void> loadSummary() async {
    if (isClosed) {
      return;
    }
    emit(const AdminDashboardLoading());

    final result = await _repository.getDashboardSummary();
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminDashboardSummary>(:final data):
        emit(AdminDashboardLoaded(data));
      case ApiError<AdminDashboardSummary>(:final failure):
        emit(AdminDashboardFailure(failure));
    }
  }
}
