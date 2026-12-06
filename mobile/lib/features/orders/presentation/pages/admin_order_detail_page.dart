import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/admin_customer_info_card.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_detail_sections.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_state_views.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/ship_order_dialog.dart';

class AdminOrderDetailPage extends StatelessWidget {
  const AdminOrderDetailPage({
    required this.onBack,
    this.onOrderUpdated,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onOrderUpdated;

  Future<void> _handleShipWithTracking(
    BuildContext context,
    OrderSummary order,
  ) async {
    final tracking =
        await ShipOrderDialog.show(context, orderCode: order.orderCode);
    if (tracking == null || !context.mounted) {
      return;
    }
    final ok = await context.read<AdminOrderDetailCubit>().updateStatus(
          status: 'shipped',
          trackingNumber: tracking,
        );
    if (ok) {
      onOrderUpdated?.call();
    }
  }

  Future<void> _confirmStatusTransition(
    BuildContext context, {
    required String targetStatus,
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
        ),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(88, 44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final ok = await context
          .read<AdminOrderDetailCubit>()
          .updateStatus(status: targetStatus);
      if (ok) {
        onOrderUpdated?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvasBg,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Detail Pesanan Admin'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<AdminOrderDetailCubit, AdminOrderDetailState>(
        listenWhen: (prev, curr) =>
            (curr.actionMessage != null &&
                curr.actionMessage != prev.actionMessage) ||
            (curr.actionError != null && curr.actionError != prev.actionError),
        listener: (context, state) {
          final messenger = ScaffoldMessenger.of(context);
          if (state.actionError != null) {
            messenger.showSnackBar(SnackBar(content: Text(state.actionError!)));
          } else if (state.actionMessage != null) {
            messenger.showSnackBar(
              SnackBar(content: Text(state.actionMessage!)),
            );
          }
          context.read<AdminOrderDetailCubit>().clearFeedback();
        },
        builder: (context, state) {
          switch (state.status) {
            case AdminOrderDetailStatus.initial:
            case AdminOrderDetailStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case AdminOrderDetailStatus.error:
              return OrdersErrorView(
                message: state.failure?.message ?? 'Gagal memuat pesanan.',
                onRetry: () =>
                    context.read<AdminOrderDetailCubit>().loadDetail(),
              );
            case AdminOrderDetailStatus.populated:
              final order = state.order!;
              return Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => context
                          .read<AdminOrderDetailCubit>()
                          .loadDetail(showLoading: false),
                      child: ListView(
                        padding: const EdgeInsets.all(AppSpacing.screenMargin),
                        children: [
                          OrderDetailStatusSection(
                            order: order,
                            isAdminView: true,
                          ),
                          if (order.customer != null) ...[
                            const SizedBox(height: AppSpacing.smMd),
                            AdminCustomerInfoCard(customer: order.customer!),
                          ],
                          const SizedBox(height: AppSpacing.smMd),
                          OrderDetailShippingSection(order: order),
                          const SizedBox(height: AppSpacing.smMd),
                          OrderDetailItemsAndCostSection(order: order),
                        ],
                      ),
                    ),
                  ),
                  _buildActionBar(context, state, order),
                ],
              );
          }
        },
      ),
    );
  }

  Widget _buildActionBar(
    BuildContext context,
    AdminOrderDetailState state,
    OrderSummary order,
  ) {
    final isPaid = order.paymentStatus == 'paid';
    final canShip = isPaid &&
        order.status == 'processing' &&
        order.fulfillmentMethod == 'expedition';
    final canReadyPickup = isPaid &&
        order.status == 'processing' &&
        order.fulfillmentMethod == 'pickup';
    final canComplete = isPaid &&
        (order.status == 'ready_for_pickup' || order.status == 'shipped');

    if (!canShip && !canReadyPickup && !canComplete) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        decoration: const BoxDecoration(
          color: AppColors.canvasBg,
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: canShip
              ? ElevatedButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () => _handleShipWithTracking(context, order),
                  child: state.isSubmitting
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const Text('Kirim & Input Resi'),
                )
              : canReadyPickup
                  ? ElevatedButton(
                      onPressed: state.isSubmitting
                          ? null
                          : () => _confirmStatusTransition(
                                context,
                                targetStatus: 'ready_for_pickup',
                                title: 'Tandai Siap Diambil',
                                message:
                                    'Pesanan ${order.orderCode} sudah siap diambil pelanggan di toko?',
                                confirmLabel: 'Ya, Siap Diambil',
                              ),
                      child: state.isSubmitting
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : const Text('Siap Diambil'),
                    )
                  : OutlinedButton(
                      onPressed: state.isSubmitting
                          ? null
                          : () => _confirmStatusTransition(
                                context,
                                targetStatus: 'completed',
                                title: 'Selesaikan Pesanan',
                                message:
                                    'Konfirmasi bahwa pesanan ${order.orderCode} telah selesai diserahkan.',
                                confirmLabel: 'Tandai Selesai',
                              ),
                      child: state.isSubmitting
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : const Text('Tandai Selesai'),
                    ),
        ),
      ),
    );
  }
}
