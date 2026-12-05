import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_state.dart';

class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._repository) : super(const LoginInitial());

  final AuthRepository _repository;

  Future<void> submit({
    required String email,
    required String password,
  }) async {
    if (state is LoginLoading) {
      return;
    }

    emit(const LoginLoading());

    final result = await _repository.login(
      email: email.trim(),
      password: password,
    );

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AuthUser>(:final data):
        emit(LoginSuccess(data));
      case ApiError<AuthUser>(:final failure):
        emit(LoginFailure(failure));
    }
  }
}
