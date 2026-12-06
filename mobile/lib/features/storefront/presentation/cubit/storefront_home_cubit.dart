import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

sealed class StorefrontHomeState extends Equatable {
  const StorefrontHomeState();
}

final class StorefrontHomeInitial extends StorefrontHomeState {
  const StorefrontHomeInitial();

  @override
  List<Object?> get props => [];
}

final class StorefrontHomeLoading extends StorefrontHomeState {
  const StorefrontHomeLoading();

  @override
  List<Object?> get props => [];
}

final class StorefrontHomeLoaded extends StorefrontHomeState {
  const StorefrontHomeLoaded(this.highlights);

  final StorefrontHighlights highlights;

  @override
  List<Object?> get props => [highlights];
}

final class StorefrontHomeFailure extends StorefrontHomeState {
  const StorefrontHomeFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

class StorefrontHomeCubit extends Cubit<StorefrontHomeState> {
  StorefrontHomeCubit(this._repository) : super(const StorefrontHomeInitial());

  final StorefrontRepository _repository;

  Future<void> loadHighlights() async {
    if (isClosed) return;
    emit(const StorefrontHomeLoading());

    final result = await _repository.getHighlights();
    if (isClosed) return;

    switch (result) {
      case ApiSuccess<StorefrontHighlights>(:final data):
        emit(StorefrontHomeLoaded(data));
      case ApiError<StorefrontHighlights>(:final failure):
        emit(StorefrontHomeFailure(failure));
    }
  }
}
