import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_state.dart';

class HealthCheckCubit extends Cubit<HealthCheckState> {
  HealthCheckCubit(this._repository) : super(const HealthCheckInitial());

  final HealthRepository _repository;

  Future<void> checkHealth() async {
    // Double-submit guard di level logika state
    if (state is HealthCheckLoading) {
      return;
    }

    emit(const HealthCheckLoading());

    final ApiResult<HealthStatus> result = await _repository.getHealth();

    // Close-safety guard jika widget/cubit sudah ditutup sebelum response tiba
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<HealthStatus>(:final data):
        emit(HealthCheckSuccess(data));
      case ApiError<HealthStatus>(:final failure):
        emit(HealthCheckFailure(failure));
    }
  }
}
