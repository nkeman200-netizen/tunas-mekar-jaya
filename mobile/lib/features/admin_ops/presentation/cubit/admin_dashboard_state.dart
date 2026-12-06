import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';

sealed class AdminDashboardState extends Equatable {
  const AdminDashboardState();
}

final class AdminDashboardInitial extends AdminDashboardState {
  const AdminDashboardInitial();

  @override
  List<Object?> get props => [];
}

final class AdminDashboardLoading extends AdminDashboardState {
  const AdminDashboardLoading();

  @override
  List<Object?> get props => [];
}

final class AdminDashboardLoaded extends AdminDashboardState {
  const AdminDashboardLoaded(this.summary);

  final AdminDashboardSummary summary;

  @override
  List<Object?> get props => [summary];
}

final class AdminDashboardFailure extends AdminDashboardState {
  const AdminDashboardFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
