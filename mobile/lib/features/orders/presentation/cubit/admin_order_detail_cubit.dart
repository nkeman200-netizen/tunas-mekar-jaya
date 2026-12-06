import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_state.dart';

class AdminOrderDetailCubit extends Cubit<AdminOrderDetailState> {
  AdminOrderDetailCubit({
    required this.orderId,
    required this.repository,
  }) : super(const AdminOrderDetailState());

  final int orderId;
  final OrdersRepository repository;
  int _requestSeq = 0;

  static final RegExp trackingNumberPattern = RegExp(r'^[A-Za-z0-9\-/_ ]+$');

  static String? validateTrackingNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Nomor resi pengiriman wajib diisi.';
    }
    if (trimmed.length < 3 || trimmed.length > 100) {
      return 'Nomor resi harus 3 sampai 100 karakter.';
    }
    if (!trackingNumberPattern.hasMatch(trimmed)) {
      return 'Nomor resi hanya boleh berisi huruf, angka, spasi, -, /, atau _.';
    }
    return null;
  }

  Future<void> loadDetail({bool showLoading = true}) async {
    final seq = ++_requestSeq;
    emit(
      state.copyWith(
        status: showLoading ? AdminOrderDetailStatus.loading : state.status,
        clearFailure: true,
        clearActionError: true,
      ),
    );

    final result = await repository.fetchAdminOrderDetail(orderId);
    if (isClosed || seq != _requestSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: AdminOrderDetailStatus.populated,
            order: data,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            status: state.order != null
                ? AdminOrderDetailStatus.populated
                : AdminOrderDetailStatus.error,
            failure: state.order == null ? failure : null,
            actionError: state.order != null ? failure.message : null,
          ),
        );
    }
  }

  Future<bool> updateStatus({
    required String status,
    String? trackingNumber,
  }) async {
    if (state.isSubmitting) {
      return false;
    }

    String? normalizedTracking;
    if (status == 'shipped') {
      final err = validateTrackingNumber(trackingNumber ?? '');
      if (err != null) {
        emit(state.copyWith(actionError: err, clearActionMessage: true));
        return false;
      }
      normalizedTracking = trackingNumber!.trim();
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await repository.updateAdminOrderStatus(
      orderId: orderId,
      status: status,
      trackingNumber: normalizedTracking,
    );
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: AdminOrderDetailStatus.populated,
            order: data,
            isSubmitting: false,
            actionMessage: _successMessageFor(status),
          ),
        );
        return true;
      case ApiError(:final failure):
        final isConflict = failure is ServerFailure && failure.statusCode == 409;
        if (isConflict) {
          final latest = await repository.fetchAdminOrderDetail(orderId);
          if (isClosed) {
            return false;
          }
          if (latest case ApiSuccess(:final data)) {
            emit(
              state.copyWith(
                status: AdminOrderDetailStatus.populated,
                order: data,
                isSubmitting: false,
                actionError: failure.message,
              ),
            );
            return false;
          }
        }
        emit(
          state.copyWith(
            isSubmitting: false,
            actionError: failure.message,
          ),
        );
        return false;
    }
  }

  void clearFeedback() {
    emit(state.copyWith(clearActionError: true, clearActionMessage: true));
  }

  String _successMessageFor(String status) {
    switch (status) {
      case 'shipped':
        return 'Pesanan berhasil dikirim dan nomor resi disimpan.';
      case 'ready_for_pickup':
        return 'Pesanan diperbarui menjadi Siap Diambil di Toko.';
      case 'completed':
        return 'Pesanan berhasil ditandai Selesai.';
      default:
        return 'Status pesanan berhasil diperbarui.';
    }
  }
}
