import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

enum OwnerSalesReportStatus { initial, loading, loaded, error }

class OwnerSalesReportState extends Equatable {
  const OwnerSalesReportState({
    this.status = OwnerSalesReportStatus.initial,
    this.selectedPeriod = SalesReportPeriod.last30Days,
    this.customStartDate,
    this.customEndDate,
    this.report,
    this.isRefreshing = false,
    this.loadFailure,
    this.actionFailure,
  });

  final OwnerSalesReportStatus status;
  final SalesReportPeriod selectedPeriod;
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final OwnerSalesReport? report;
  final bool isRefreshing;
  final AppFailure? loadFailure;
  final AppFailure? actionFailure;

  OwnerSalesReportState copyWith({
    OwnerSalesReportStatus? status,
    SalesReportPeriod? selectedPeriod,
    DateTime? customStartDate,
    DateTime? customEndDate,
    bool clearCustomDates = false,
    OwnerSalesReport? report,
    bool clearReport = false,
    bool? isRefreshing,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
  }) {
    return OwnerSalesReportState(
      status: status ?? this.status,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      customStartDate:
          clearCustomDates ? null : (customStartDate ?? this.customStartDate),
      customEndDate:
          clearCustomDates ? null : (customEndDate ?? this.customEndDate),
      report: clearReport ? null : (report ?? this.report),
      isRefreshing: isRefreshing ?? this.isRefreshing,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      actionFailure:
          clearActionFailure ? null : (actionFailure ?? this.actionFailure),
    );
  }

  @override
  List<Object?> get props => [
        status,
        selectedPeriod,
        customStartDate,
        customEndDate,
        report,
        isRefreshing,
        loadFailure,
        actionFailure,
      ];
}

class OwnerSalesReportCubit extends Cubit<OwnerSalesReportState> {
  OwnerSalesReportCubit({required this.repository})
      : super(const OwnerSalesReportState());

  static const int maxCustomDays = 90;

  final AdminReportsRepository repository;
  int _reqSeq = 0;

  Future<void> loadReport() async {
    await _fetchForCurrentSelection(clearExistingReport: state.report == null);
  }

  Future<void> selectPeriod(SalesReportPeriod period) async {
    if (period == SalesReportPeriod.custom) {
      return;
    }
    if (period == state.selectedPeriod &&
        state.status == OwnerSalesReportStatus.loaded) {
      return;
    }

    await _fetchForCurrentSelection(
      clearExistingReport: true,
      nextPeriod: period,
      clearCustomDates: true,
    );
  }

  Future<bool> selectCustomRange(DateTime startDate, DateTime endDate) async {
    final startUtcDay = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final endUtcDay = DateTime.utc(endDate.year, endDate.month, endDate.day);

    if (startUtcDay.isAfter(endUtcDay)) {
      emit(
        state.copyWith(
          actionFailure: const ValidationFailure(
            message: 'Tanggal mulai tidak boleh lebih akhir dari tanggal berakhir.',
            fieldErrors: {},
          ),
        ),
      );
      return false;
    }

    final inclusiveDays = endUtcDay.difference(startUtcDay).inDays + 1;
    if (inclusiveDays > maxCustomDays) {
      emit(
        state.copyWith(
          actionFailure: const ValidationFailure(
            message: 'Rentang tanggal custom maksimal 90 hari.',
            fieldErrors: {},
          ),
        ),
      );
      return false;
    }

    final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day);
    final normalizedEnd = DateTime(endDate.year, endDate.month, endDate.day);

    await _fetchForCurrentSelection(
      clearExistingReport: true,
      nextPeriod: SalesReportPeriod.custom,
      nextCustomStart: normalizedStart,
      nextCustomEnd: normalizedEnd,
    );
    return true;
  }

  Future<void> refresh() async {
    await _fetchForCurrentSelection(clearExistingReport: false);
  }

  void clearActionFailure() {
    emit(state.copyWith(clearActionFailure: true));
  }

  Future<void> _fetchForCurrentSelection({
    required bool clearExistingReport,
    SalesReportPeriod? nextPeriod,
    DateTime? nextCustomStart,
    DateTime? nextCustomEnd,
    bool clearCustomDates = false,
  }) async {
    final seq = ++_reqSeq;
    final targetPeriod = nextPeriod ?? state.selectedPeriod;
    final targetStart = clearCustomDates
        ? null
        : (nextCustomStart ?? state.customStartDate);
    final targetEnd =
        clearCustomDates ? null : (nextCustomEnd ?? state.customEndDate);
    final hasExisting = !clearExistingReport && state.report != null;

    emit(
      state.copyWith(
        selectedPeriod: targetPeriod,
        customStartDate: targetStart,
        customEndDate: targetEnd,
        clearCustomDates: clearCustomDates,
        status: hasExisting ? state.status : OwnerSalesReportStatus.loading,
        isRefreshing: hasExisting,
        clearReport: clearExistingReport,
        clearLoadFailure: true,
        clearActionFailure: true,
      ),
    );

    final result = await repository.getSalesReport(
      period: targetPeriod,
      startDate: targetPeriod == SalesReportPeriod.custom ? targetStart : null,
      endDate: targetPeriod == SalesReportPeriod.custom ? targetEnd : null,
    );

    if (isClosed || seq != _reqSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: OwnerSalesReportStatus.loaded,
            report: data,
            isRefreshing: false,
            clearLoadFailure: true,
            clearActionFailure: true,
          ),
        );
      case ApiError(:final failure):
        if (hasExisting) {
          emit(
            state.copyWith(
              isRefreshing: false,
              actionFailure: failure,
            ),
          );
        } else {
          emit(
            state.copyWith(
              status: OwnerSalesReportStatus.error,
              isRefreshing: false,
              loadFailure: failure,
            ),
          );
        }
    }
  }
}
