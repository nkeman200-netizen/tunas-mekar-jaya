import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_state.dart';

class HelpCubit extends Cubit<HelpState> {
  HelpCubit(this._repository) : super(const HelpInitial());

  final HelpRepository _repository;

  Future<void> loadStoreHelp() async {
    if (state is HelpLoading) {
      return;
    }

    emit(const HelpLoading());

    final result = await _repository.fetchStoreHelp();
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<StoreHelpInfo>(:final data):
        emit(HelpLoaded(data));
      case ApiError<StoreHelpInfo>(:final failure):
        emit(HelpFailure(failure));
    }
  }
}
