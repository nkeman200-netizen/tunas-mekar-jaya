import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_state.dart';

class ChangePasswordCubit extends Cubit<ChangePasswordState> {
  ChangePasswordCubit(this._repository) : super(const ChangePasswordInitial());

  final AuthRepository _repository;

  Future<void> submit({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (state is ChangePasswordLoading) {
      return;
    }

    emit(const ChangePasswordLoading());

    final result = await _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        emit(const ChangePasswordSuccess());
      case ApiError<void>(:final failure):
        emit(ChangePasswordFailure(failure));
    }
  }
}
