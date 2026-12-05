import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

sealed class RegisterState extends Equatable {
  const RegisterState();

  @override
  List<Object?> get props => [];
}

final class RegisterInitial extends RegisterState {
  const RegisterInitial();
}

final class RegisterLoading extends RegisterState {
  const RegisterLoading();
}

final class RegisterSuccess extends RegisterState {
  const RegisterSuccess(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class RegisterFailure extends RegisterState {
  const RegisterFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
