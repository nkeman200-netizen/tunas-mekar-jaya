import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

class AdminStoreSettingsState extends Equatable {
  const AdminStoreSettingsState({
    this.isLoading = false,
    this.loadFailure,
    this.settings,
    this.isSubmitting = false,
    this.submitFailure,
    this.savedNotice,
  });

  final bool isLoading;
  final AppFailure? loadFailure;
  final StoreSettings? settings;
  final bool isSubmitting;
  final AppFailure? submitFailure;
  final String? savedNotice;

  AdminStoreSettingsState copyWith({
    bool? isLoading,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    StoreSettings? settings,
    bool? isSubmitting,
    AppFailure? submitFailure,
    bool clearSubmitFailure = false,
    String? savedNotice,
    bool clearSavedNotice = false,
  }) {
    return AdminStoreSettingsState(
      isLoading: isLoading ?? this.isLoading,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      settings: settings ?? this.settings,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submitFailure:
          clearSubmitFailure ? null : (submitFailure ?? this.submitFailure),
      savedNotice: clearSavedNotice ? null : (savedNotice ?? this.savedNotice),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        loadFailure,
        settings,
        isSubmitting,
        submitFailure,
        savedNotice,
      ];
}
