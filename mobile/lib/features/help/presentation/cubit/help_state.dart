import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';

sealed class HelpState extends Equatable {
  const HelpState();

  @override
  List<Object?> get props => [];
}

final class HelpInitial extends HelpState {
  const HelpInitial();
}

final class HelpLoading extends HelpState {
  const HelpLoading();
}

final class HelpLoaded extends HelpState {
  const HelpLoaded(this.info);

  final StoreHelpInfo info;

  @override
  List<Object?> get props => [info];
}

final class HelpFailure extends HelpState {
  const HelpFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
