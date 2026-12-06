import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_state.dart';

class EditProfileCubit extends Cubit<EditProfileState> {
  EditProfileCubit(this._repository) : super(const EditProfileInitial());

  final ProfileRepository _repository;

  Future<void> submit({
    required String name,
    required String? phone,
  }) async {
    if (state is EditProfileLoading) {
      return;
    }

    emit(const EditProfileLoading());

    final trimmedPhone = phone?.trim();
    final normalizedPhone =
        (trimmedPhone == null || trimmedPhone.isEmpty) ? null : trimmedPhone;

    final result = await _repository.updateProfile(
      name: name.trim(),
      phone: normalizedPhone,
    );

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AuthUser>(:final data):
        emit(EditProfileSuccess(data));
      case ApiError<AuthUser>(:final failure):
        emit(EditProfileFailure(failure));
    }
  }
}
