import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_state.dart';

class CustomerOrderDetailCubit extends Cubit<CustomerOrderDetailState> {
  CustomerOrderDetailCubit({
    required this.orderId,
    required this.repository,
  }) : super(const CustomerOrderDetailState());

  final int orderId;
  final OrdersRepository repository;
  int _requestSeq = 0;

  Future<void> loadDetail({bool showLoading = true}) async {
    final seq = ++_requestSeq;
    emit(
      state.copyWith(
        status: showLoading ? CustomerOrderDetailStatus.loading : state.status,
        clearFailure: true,
        clearActionError: true,
      ),
    );

    final result = await repository.fetchCustomerOrderDetail(orderId);
    if (isClosed || seq != _requestSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: CustomerOrderDetailStatus.populated,
            order: data,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            status: state.order != null
                ? CustomerOrderDetailStatus.populated
                : CustomerOrderDetailStatus.error,
            failure: state.order == null ? failure : null,
            actionError: state.order != null ? failure.message : null,
          ),
        );
    }
  }

  Future<bool> confirmReceived() async {
    if (state.isActionSubmitting) {
      return false;
    }

    emit(
      state.copyWith(
        isActionSubmitting: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await repository.confirmReceived(orderId);
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            status: CustomerOrderDetailStatus.populated,
            order: data,
            isActionSubmitting: false,
            actionMessage: 'Pesanan berhasil dikonfirmasi telah diterima.',
          ),
        );
        return true;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isActionSubmitting: false,
            actionError: failure.message,
          ),
        );
        return false;
    }
  }

  Future<BuyAgainResult?> buyAgain() async {
    if (state.isActionSubmitting) {
      return null;
    }

    emit(
      state.copyWith(
        isActionSubmitting: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await repository.buyAgain(orderId);
    if (isClosed) {
      return null;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final skippedNote = data.skippedItems.isNotEmpty
            ? ' (${data.skippedItems.length} item tidak tersedia dilewati)'
            : '';
        emit(
          state.copyWith(
            isActionSubmitting: false,
            actionMessage:
                '${data.addedItems.length} produk ditambahkan ke keranjang.$skippedNote',
          ),
        );
        return data;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isActionSubmitting: false,
            actionError: failure.message,
          ),
        );
        return null;
    }
  }

  Future<bool> cancelOrder({String? reason}) async {
    if (state.isActionSubmitting) {
      return false;
    }

    emit(
      state.copyWith(
        isActionSubmitting: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    final result = await repository.cancelCustomerOrder(
      orderId: orderId,
      reason: reason,
    );
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess(:final data):
        final msg = data.status == 'cancel_requested'
            ? 'Pengajuan pembatalan dikirim ke Owner Toko.'
            : 'Pesanan berhasil dibatalkan dan stok dikembalikan.';
        emit(
          state.copyWith(
            status: CustomerOrderDetailStatus.populated,
            order: data,
            isActionSubmitting: false,
            actionMessage: msg,
          ),
        );
        return true;
      case ApiError(:final failure):
        final isExpired = failure is ServerFailure &&
            failure.code == 'ORDER_PAYMENT_EXPIRED';
        if (isExpired) {
          await loadDetail(showLoading: false);
          if (isClosed) {
            return false;
          }
        }
        emit(
          state.copyWith(
            isActionSubmitting: false,
            actionError: failure.message,
          ),
        );
        return false;
    }
  }

  void clearFeedback() {
    emit(state.copyWith(clearActionError: true, clearActionMessage: true));
  }
}
