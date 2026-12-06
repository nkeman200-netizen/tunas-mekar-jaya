import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/admin_order_card.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_filter_header.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_state_views.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({
    required this.onBack,
    required this.onOpenDetail,
    this.refreshSignal,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<OrderSummary> onOpenDetail;
  final ValueListenable<int>? refreshSignal;

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.refreshSignal?.addListener(_onRefreshSignal);
  }

  @override
  void didUpdateWidget(covariant AdminOrdersPage oldWidget) {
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
      context.read<AdminOrdersCubit>().refresh();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      context.read<AdminOrdersCubit>().loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = AdminOrderTab.values
        .map((t) => OrderTabItem<AdminOrderTab>(value: t, label: t.label))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.canvasBg,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Pesanan Masuk'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<AdminOrdersCubit, AdminOrdersState>(
        listenWhen: (prev, curr) =>
            curr.actionError != null && curr.actionError != prev.actionError,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionError!)),
          );
          context.read<AdminOrdersCubit>().clearFeedback();
        },
        builder: (context, state) {
          return Column(
            children: [
              OrdersFilterHeader<AdminOrderTab>(
                tabs: tabs,
                selectedTab: state.activeTab,
                onSelectTab: (tab) =>
                    context.read<AdminOrdersCubit>().selectTab(tab),
                searchController: _searchController,
                searchHint: 'Cari kode order, resi, pelanggan, atau produk...',
                onSubmitSearch: (q) =>
                    context.read<AdminOrdersCubit>().search(q),
                onClearSearch: () {
                  _searchController.clear();
                  context.read<AdminOrdersCubit>().search('');
                },
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, AdminOrdersState state) {
    switch (state.status) {
      case AdminOrdersStatus.initial:
      case AdminOrdersStatus.loading:
        return const OrdersLoadingView();
      case AdminOrdersStatus.error:
        return OrdersErrorView(
          message: state.failure?.message ?? 'Gagal memuat daftar pesanan.',
          onRetry: () => context.read<AdminOrdersCubit>().loadOrders(),
        );
      case AdminOrdersStatus.empty:
        return OrdersEmptyView(
          title: 'Tidak Ada Pesanan Masuk',
          subtitle: 'Belum ada pesanan pada tab atau kata kunci pencarian ini.',
          actionLabel:
              state.activeTab != AdminOrderTab.all || state.searchQuery.isNotEmpty
                  ? 'Reset Filter'
                  : null,
          onAction: () {
            _searchController.clear();
            context.read<AdminOrdersCubit>().resetFilters();
          },
        );
      case AdminOrdersStatus.populated:
        return RefreshIndicator(
          onRefresh: () => context.read<AdminOrdersCubit>().refresh(),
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
              return AdminOrderCard(
                order: order,
                onTapDetail: () => widget.onOpenDetail(order),
              );
            },
          ),
        );
    }
  }
}
