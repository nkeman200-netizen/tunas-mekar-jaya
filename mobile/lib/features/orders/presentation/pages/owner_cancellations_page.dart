import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_state.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_list_utils.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_filter_header.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/orders_state_views.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/owner_cancellation_card.dart';

class OwnerCancellationsPage extends StatefulWidget {
  const OwnerCancellationsPage({
    required this.onBack,
    this.onMutationSuccess,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onMutationSuccess;

  @override
  State<OwnerCancellationsPage> createState() => _OwnerCancellationsPageState();
}

class _OwnerCancellationsPageState extends State<OwnerCancellationsPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      context.read<OwnerCancellationsCubit>().loadMore();
    }
  }

  Future<void> _confirmApprove(OrderSummary order) async {
    final confirmed = await showOwnerDecisionDialog(
      context,
      title: 'Setujui Pembatalan?',
      message:
          'Pesanan ${order.orderCode} akan dibatalkan, stok produk dipulihkan otomatis, dan status dana masuk ke antrean Menunggu Refund.',
      confirmLabel: 'Ya, Setujui',
    );
    if (confirmed && mounted) {
      final ok = await context
          .read<OwnerCancellationsCubit>()
          .approveCancellation(order.id);
      if (ok) {
        widget.onMutationSuccess?.call();
      }
    }
  }

  Future<void> _confirmReject(OrderSummary order) async {
    final confirmed = await showOwnerDecisionDialog(
      context,
      title: 'Tolak Pengajuan Batal?',
      message:
          'Pesanan ${order.orderCode} akan dikembalikan ke status Diproses Toko tanpa memulihkan stok.',
      confirmLabel: 'Ya, Tolak',
      isDanger: true,
    );
    if (confirmed && mounted) {
      final ok = await context
          .read<OwnerCancellationsCubit>()
          .rejectCancellation(order.id);
      if (ok) {
        widget.onMutationSuccess?.call();
      }
    }
  }

  Future<void> _confirmRefundCompleted(OrderSummary order) async {
    final confirmed = await showOwnerDecisionDialog(
      context,
      title: 'Tandai Refund Selesai?',
      message:
          'Pastikan pengembalian dana untuk pesanan ${order.orderCode} telah selesai diproses melalui Midtrans/transfer.',
      confirmLabel: 'Ya, Refund Selesai',
    );
    if (confirmed && mounted) {
      final ok = await context
          .read<OwnerCancellationsCubit>()
          .markRefundCompleted(order.id);
      if (ok) {
        widget.onMutationSuccess?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = OwnerCancellationTab.values
        .map((t) => OrderTabItem<OwnerCancellationTab>(value: t, label: t.label))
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
        title: const Text('Persetujuan Batal & Refund'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<OwnerCancellationsCubit, OwnerCancellationsState>(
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
          context.read<OwnerCancellationsCubit>().clearFeedback();
        },
        builder: (context, state) {
          return Column(
            children: [
              OrdersFilterHeader<OwnerCancellationTab>(
                tabs: tabs,
                selectedTab: state.activeTab,
                onSelectTab: (tab) =>
                    context.read<OwnerCancellationsCubit>().selectTab(tab),
                searchController: _searchController,
                searchHint: 'Cari kode pesanan, pelanggan, atau resi...',
                onSubmitSearch: (q) =>
                    context.read<OwnerCancellationsCubit>().search(q),
                onClearSearch: () {
                  _searchController.clear();
                  context.read<OwnerCancellationsCubit>().search('');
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

  Widget _buildBody(BuildContext context, OwnerCancellationsState state) {
    switch (state.status) {
      case OwnerCancellationsStatus.initial:
      case OwnerCancellationsStatus.loading:
        return const OrdersLoadingView();
      case OwnerCancellationsStatus.error:
        return OrdersErrorView(
          message: state.failure?.message ??
              'Gagal memuat daftar pengajuan pembatalan.',
          onRetry: () =>
              context.read<OwnerCancellationsCubit>().loadCancellations(),
        );
      case OwnerCancellationsStatus.empty:
        final isFiltered = state.searchQuery.isNotEmpty ||
            state.activeTab != OwnerCancellationTab.pending;
        return OrdersEmptyView(
          title: isFiltered
              ? 'Tidak Ada Pengajuan Cocok'
              : 'Belum Ada Pengajuan Batal',
          subtitle: isFiltered
              ? 'Tidak ditemukan data pembatalan untuk filter atau pencarian ini.'
              : 'Antrean pengajuan pembatalan dari pelanggan akan tampil di sini.',
          actionLabel: isFiltered ? 'Reset Filter' : 'Muat Ulang',
          onAction: isFiltered
              ? () {
                  _searchController.clear();
                  context.read<OwnerCancellationsCubit>().resetFilters();
                }
              : () => context
                  .read<OwnerCancellationsCubit>()
                  .loadCancellations(),
        );
      case OwnerCancellationsStatus.populated:
        return RefreshIndicator(
          onRefresh: () => context.read<OwnerCancellationsCubit>().refresh(),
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
              return OwnerCancellationCard(
                order: order,
                isBusy: state.busyOrderId == order.id,
                onApprove: () => _confirmApprove(order),
                onReject: () => _confirmReject(order),
                onMarkRefundCompleted: () => _confirmRefundCompleted(order),
              );
            },
          ),
        );
    }
  }
}
