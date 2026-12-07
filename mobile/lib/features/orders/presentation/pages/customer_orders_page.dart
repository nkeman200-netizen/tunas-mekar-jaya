import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/customer_order_card.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_filter_header.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_state_views.dart';

class CustomerOrdersPage extends StatefulWidget {
  const CustomerOrdersPage({
    required this.onOpenDetail,
    required this.onPayOrder,
    required this.onExploreCatalog,
    this.onBuyAgainSuccess,
    this.refreshSignal,
    super.key,
  });

  final ValueChanged<OrderSummary> onOpenDetail;
  final ValueChanged<OrderSummary> onPayOrder;
  final VoidCallback onExploreCatalog;
  final ValueChanged<BuyAgainResult>? onBuyAgainSuccess;
  final ValueListenable<int>? refreshSignal;

  @override
  State<CustomerOrdersPage> createState() => _CustomerOrdersPageState();
}

class _CustomerOrdersPageState extends State<CustomerOrdersPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.refreshSignal?.addListener(_onRefreshSignal);
  }

  @override
  void didUpdateWidget(covariant CustomerOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal?.removeListener(_onRefreshSignal);
      widget.refreshSignal?.addListener(_onRefreshSignal);
    }
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onRefreshSignal() {
    if (mounted) {
      context.read<CustomerOrdersCubit>().refresh();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      context.read<CustomerOrdersCubit>().loadMore();
    }
  }

  Future<void> _confirmAndComplete(OrderSummary order) async {
    final confirmed = await showConfirmOrderReceivedDialog(
      context,
      orderCode: order.orderCode,
    );
    if (confirmed && mounted) {
      await context.read<CustomerOrdersCubit>().confirmReceived(order.id);
    }
  }

  Future<void> _handleBuyAgain(OrderSummary order) async {
    final cubit = context.read<CustomerOrdersCubit>();
    final res = await cubit.buyAgain(order.id);
    if (res != null && mounted) {
      widget.onBuyAgainSuccess?.call(res);
    }
  }

  Future<void> _handleCancelOrder(OrderSummary order) async {
    final choice = await promptCustomerCancellationReason(
      context,
      order: order,
    );
    if (!choice.proceed || !mounted) {
      return;
    }

    await context.read<CustomerOrdersCubit>().cancelOrder(
          orderId: order.id,
          reason: choice.reason,
        );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = CustomerOrderTab.values
        .map((t) => OrderTabItem<CustomerOrderTab>(value: t, label: t.label))
        .toList(growable: false);

    return BlocConsumer<CustomerOrdersCubit, CustomerOrdersState>(
      listenWhen: (prev, curr) =>
          (curr.actionMessage != null &&
              curr.actionMessage != prev.actionMessage) ||
          (curr.actionError != null && curr.actionError != prev.actionError),
      listener: (context, state) {
        final messenger = ScaffoldMessenger.of(context);
        if (state.actionError != null) {
          messenger.showSnackBar(SnackBar(content: Text(state.actionError!)));
        } else if (state.actionMessage != null) {
          messenger.showSnackBar(SnackBar(content: Text(state.actionMessage!)));
        }
        context.read<CustomerOrdersCubit>().clearFeedback();
      },
      builder: (context, state) {
        return ColoredBox(
          color: AppColors.canvasBg,
          child: Column(
            children: [
              OrdersFilterHeader<CustomerOrderTab>(
                tabs: tabs,
                selectedTab: state.activeTab,
                onSelectTab: (tab) =>
                    context.read<CustomerOrdersCubit>().selectTab(tab),
                searchController: _searchController,
                searchHint: 'Cari nomor pesanan, resi, atau tanaman...',
                onSubmitSearch: (q) =>
                    context.read<CustomerOrdersCubit>().search(q),
                onClearSearch: () {
                  _searchController.clear();
                  context.read<CustomerOrdersCubit>().search('');
                },
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, CustomerOrdersState state) {
    switch (state.status) {
      case CustomerOrdersStatus.initial:
      case CustomerOrdersStatus.loading:
        return const OrdersLoadingView();
      case CustomerOrdersStatus.error:
        return OrdersErrorView(
          message: state.failure?.message ?? 'Gagal memuat daftar pesanan.',
          onRetry: () => context.read<CustomerOrdersCubit>().loadOrders(),
        );
      case CustomerOrdersStatus.empty:
        final isFiltered = state.searchQuery.isNotEmpty ||
            state.activeTab != CustomerOrderTab.all;
        return OrdersEmptyView(
          title: isFiltered
              ? 'Tidak Ada Pesanan Cocok'
              : 'Belum Ada Pesanan Aktif',
          subtitle: isFiltered
              ? 'Tidak ditemukan pesanan untuk filter atau pencarian ini.'
              : 'Riwayat pesanan tanaman dan perlengkapanmu akan tampil di sini.',
          actionLabel: isFiltered ? 'Reset Filter' : 'Jelajahi Katalog',
          onAction: isFiltered
              ? () {
                  _searchController.clear();
                  context.read<CustomerOrdersCubit>().resetFilters();
                }
              : widget.onExploreCatalog,
        );
      case CustomerOrdersStatus.populated:
        return RefreshIndicator(
          onRefresh: () => context.read<CustomerOrdersCubit>().refresh(),
          child: ListView.separated(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            itemCount: state.orders.length + (state.isLoadingMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
            itemBuilder: (context, index) {
              if (index >= state.orders.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final order = state.orders[index];
              return CustomerOrderCard(
                order: order,
                isBusy: state.busyOrderId == order.id,
                onTapDetail: () => widget.onOpenDetail(order),
                onPayNow: () => widget.onPayOrder(order),
                onCancelOrder: () => _handleCancelOrder(order),
                onConfirmReceived: () => _confirmAndComplete(order),
                onBuyAgain: () => _handleBuyAgain(order),
              );
            },
          ),
        );
    }
  }
}
