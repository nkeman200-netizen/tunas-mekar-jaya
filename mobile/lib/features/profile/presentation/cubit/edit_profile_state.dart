import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

sealed class EditProfileState extends Equatable {
  const EditProfileState();

  @override
  List<Object?> get props => [];
}

final class EditProfileInitial extends EditProfileState {
  const EditProfileInitial();
}

final class EditProfileLoading extends EditProfileState {
  const EditProfileLoading();
}

final class EditProfileSuccess extends EditProfileState {
  const EditProfileSuccess(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class EditProfileFailure extends EditProfileState {
  const EditProfileFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
