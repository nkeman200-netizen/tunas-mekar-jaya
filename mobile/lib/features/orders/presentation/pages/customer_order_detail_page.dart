import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_detail_sections.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_state_views.dart';

class CustomerOrderDetailPage extends StatelessWidget {
  const CustomerOrderDetailPage({
    required this.onBack,
    required this.onPayOrder,
    this.onBuyAgainSuccess,
    this.onOrderUpdated,
    this.onWriteReview,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<OrderSummary> onPayOrder;
  final ValueChanged<BuyAgainResult>? onBuyAgainSuccess;
  final VoidCallback? onOrderUpdated;
  final Future<bool?> Function(OrderSummary order, OrderItemSummary item)?
      onWriteReview;

  Future<void> _confirmReceived(
    BuildContext context,
    OrderSummary order,
  ) async {
    final confirmed = await showConfirmOrderReceivedDialog(
      context,
      orderCode: order.orderCode,
    );
    if (confirmed && context.mounted) {
      final ok =
          await context.read<CustomerOrderDetailCubit>().confirmReceived();
      if (ok) {
        onOrderUpdated?.call();
      }
    }
  }

  Future<void> _handleBuyAgain(BuildContext context) async {
    final cubit = context.read<CustomerOrderDetailCubit>();
    final result = await cubit.buyAgain();
    if (result != null && context.mounted) {
      onBuyAgainSuccess?.call(result);
    }
  }

  Future<void> _handleCancelOrder(
    BuildContext context,
    OrderSummary order,
  ) async {
    final choice = await promptCustomerCancellationReason(
      context,
      order: order,
    );
    if (!choice.proceed || !context.mounted) {
      return;
    }

    final ok = await context
        .read<CustomerOrderDetailCubit>()
        .cancelOrder(reason: choice.reason);
    if (ok) {
      onOrderUpdated?.call();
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
        title: const Text('Detail Pesanan'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<CustomerOrderDetailCubit, CustomerOrderDetailState>(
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
          context.read<CustomerOrderDetailCubit>().clearFeedback();
        },
        builder: (context, state) {
          switch (state.status) {
            case CustomerOrderDetailStatus.initial:
            case CustomerOrderDetailStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case CustomerOrderDetailStatus.error:
              return OrdersErrorView(
                message: state.failure?.message ?? 'Gagal memuat detail pesanan.',
                onRetry: () =>
                    context.read<CustomerOrderDetailCubit>().loadDetail(),
              );
            case CustomerOrderDetailStatus.populated:
              final order = state.order!;
              return Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => context
                          .read<CustomerOrderDetailCubit>()
                          .loadDetail(showLoading: false),
                      child: ListView(
                        padding: const EdgeInsets.all(AppSpacing.screenMargin),
                        children: [
                          OrderDetailStatusSection(order: order),
                          const SizedBox(height: AppSpacing.smMd),
                          OrderDetailShippingSection(order: order),
                          const SizedBox(height: AppSpacing.smMd),
                          OrderDetailItemsAndCostSection(
                            order: order,
                            onWriteReview: onWriteReview == null
                                ? null
                                : (item) async {
                                    final saved =
                                        await onWriteReview!(order, item);
                                    if (saved == true && context.mounted) {
                                      await context
                                          .read<CustomerOrderDetailCubit>()
                                          .loadDetail(showLoading: false);
                                      onOrderUpdated?.call();
                                    }
                                  },
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildBottomCta(context, state, order),
                ],
              );
          }
        },
      ),
    );
  }

  Widget _buildBottomCta(
    BuildContext context,
    CustomerOrderDetailState state,
    OrderSummary order,
  ) {
    final canPay = order.status == 'pending_payment';
    final canRequestCancel =
        order.status == 'processing' && order.paymentStatus == 'paid';
    final canConfirm =
        order.status == 'shipped' || order.status == 'ready_for_pickup';
    final canBuyAgain = order.status == 'completed';

    if (!canPay && !canRequestCancel && !canConfirm && !canBuyAgain) {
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: canPay
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(44, 48),
                        ),
                        onPressed: state.isActionSubmitting
                            ? null
                            : () => _handleCancelOrder(context, order),
                        child: const Text('Batalkan'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(44, 48),
                        ),
                        onPressed: state.isActionSubmitting
                            ? null
                            : () => onPayOrder(order),
                        child: state.isActionSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Bayar Sekarang'),
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  child: canRequestCancel
                      ? OutlinedButton(
                          onPressed: state.isActionSubmitting
                              ? null
                              : () => _handleCancelOrder(context, order),
                          child: state.isActionSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Ajukan Pembatalan'),
                        )
                      : canBuyAgain
                          ? OutlinedButton(
                              onPressed: state.isActionSubmitting
                                  ? null
                                  : () => _handleBuyAgain(context),
                              child: state.isActionSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Text('Beli Lagi'),
                            )
                          : ElevatedButton(
                              onPressed: state.isActionSubmitting
                                  ? null
                                  : () => _confirmReceived(context, order),
                              child: state.isActionSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Text('Pesanan Diterima'),
                            ),
                ),
        ),
      ),
    );
  }
}
