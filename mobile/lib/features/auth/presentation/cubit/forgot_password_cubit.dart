import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_state.dart';

class ForgotPasswordCubit extends Cubit<ForgotPasswordState> {
  ForgotPasswordCubit(this._repository) : super(const ForgotPasswordInitial());

  final AuthRepository _repository;

  Future<void> submit({required String email}) async {
    if (state is ForgotPasswordLoading) {
      return;
    }

    final trimmedEmail = email.trim();
    emit(const ForgotPasswordLoading());

    final result = await _repository.forgotPassword(email: trimmedEmail);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        emit(ForgotPasswordSuccess(email: trimmedEmail));
      case ApiError<void>(:final failure):
        emit(ForgotPasswordFailure(failure));
    }
  }
}
