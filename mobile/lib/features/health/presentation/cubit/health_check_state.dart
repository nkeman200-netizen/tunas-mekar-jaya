import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';

sealed class HealthCheckState extends Equatable {
  const HealthCheckState();

  @override
  List<Object?> get props => [];
}

final class HealthCheckInitial extends HealthCheckState {
  const HealthCheckInitial();
}

final class HealthCheckLoading extends HealthCheckState {
  const HealthCheckLoading();
}

final class HealthCheckSuccess extends HealthCheckState {
  const HealthCheckSuccess(this.status);

  final HealthStatus status;

  @override
  List<Object?> get props => [status];
}

final class HealthCheckFailure extends HealthCheckState {
  const HealthCheckFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
