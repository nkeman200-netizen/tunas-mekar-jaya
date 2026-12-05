import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_state.dart';

class RegisterCubit extends Cubit<RegisterState> {
  RegisterCubit(this._repository) : super(const RegisterInitial());

  final AuthRepository _repository;

  Future<void> submit({
    required String name,
    required String email,
    required String password,
  }) async {
    if (state is RegisterLoading) {
      return;
    }

    emit(const RegisterLoading());

    final result = await _repository.register(
      name: name.trim(),
      email: email.trim(),
      password: password,
    );

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AuthUser>(:final data):
        emit(RegisterSuccess(data));
      case ApiError<AuthUser>(:final failure):
        emit(RegisterFailure(failure));
    }
  }
}
