import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_state.dart';

class AdminStoreSettingsCubit extends Cubit<AdminStoreSettingsState> {
  AdminStoreSettingsCubit(this._repository)
      : super(const AdminStoreSettingsState());

  final AdminOpsRepository _repository;

  Future<void> loadSettings() async {
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        isLoading: true,
        clearLoadFailure: true,
        clearSubmitFailure: true,
        clearSavedNotice: true,
      ),
    );

    final result = await _repository.getStoreSettings();
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<StoreSettings>(:final data):
        emit(state.copyWith(isLoading: false, settings: data));
      case ApiError<StoreSettings>(:final failure):
        emit(state.copyWith(isLoading: false, loadFailure: failure));
    }
  }

  Future<void> saveSettings(UpdateStoreSettingsInput input) async {
    if (isClosed || state.isSubmitting) {
      return;
    }
    emit(
      state.copyWith(
        isSubmitting: true,
        clearSubmitFailure: true,
        clearSavedNotice: true,
      ),
    );

    final result = await _repository.updateStoreSettings(input);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<StoreSettings>(:final data):
        emit(
          state.copyWith(
            isSubmitting: false,
            settings: data,
            savedNotice: 'Pengaturan toko berhasil disimpan.',
          ),
        );
      case ApiError<StoreSettings>(:final failure):
        emit(
          state.copyWith(
            isSubmitting: false,
            submitFailure: failure,
            clearSavedNotice: true,
          ),
        );
    }
  }

  void clearFeedback() {
    if (isClosed || state.savedNotice == null) {
      return;
    }
    emit(state.copyWith(clearSavedNotice: true));
  }
}
