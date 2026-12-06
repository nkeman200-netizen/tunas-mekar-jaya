import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_cubit.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_state.dart';

typedef SnapLauncherCallback = Future<bool> Function(
  int orderId,
  String snapRedirectUrl,
);

class PaymentStatusPage extends StatefulWidget {
  const PaymentStatusPage({
    required this.onOpenSnap,
    required this.onViewOrders,
    required this.onBackHome,
    required this.onExplore,
    super.key,
  });

  final SnapLauncherCallback onOpenSnap;
  final VoidCallback onViewOrders;
  final VoidCallback onBackHome;
  final VoidCallback onExplore;

  @override
  State<PaymentStatusPage> createState() => _PaymentStatusPageState();
}

class _PaymentStatusPageState extends State<PaymentStatusPage>
    with WidgetsBindingObserver {
  bool _isSnapOpen = false;
  int _handledSnapNonce = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }
    final cubit = context.read<PaymentStatusCubit>();
    final order = cubit.state.order;
    if (order != null &&
        order.status == 'pending_payment' &&
        !cubit.state.isBusy) {
      cubit.syncPaymentStatus();
    }
  }

  Future<void> _launchSnapAndSync(PaymentStatusState state) async {
    if (state.snapLaunchNonce <= _handledSnapNonce) return;
    if (state.order?.status != 'pending_payment') return;
    final url = state.order?.snapRedirectUrl?.trim();
    if (url == null || url.isEmpty || _isSnapOpen) return;

    _handledSnapNonce = state.snapLaunchNonce;
    _isSnapOpen = true;
    try {
      await widget.onOpenSnap(state.orderId, url);
    } finally {
      _isSnapOpen = false;
    }
    if (!mounted) return;
    final cubit = context.read<PaymentStatusCubit>();
    if (cubit.state.order?.status == 'pending_payment') {
      await cubit.syncPaymentStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentStatusCubit, PaymentStatusState>(
      listenWhen: (prev, curr) =>
          (prev.snapLaunchNonce != curr.snapLaunchNonce &&
              curr.snapLaunchNonce > 0) ||
          (prev.order?.status != curr.order?.status &&
              curr.order?.status != null &&
              curr.order!.status != 'pending_payment'),
      listener: (context, state) {
        if (_isSnapOpen &&
            state.order != null &&
            state.order!.status != 'pending_payment') {
          Navigator.of(context).maybePop(true);
          return;
        }
        _launchSnapAndSync(state);
      },
      builder: (context, state) {
        final category = state.viewCategory;

        return PopScope(
          canPop: Navigator.of(context).canPop(),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              widget.onBackHome();
            }
          },
          child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('payment_status_back_btn'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Kembali',
              onPressed: widget.onBackHome,
            ),
            title: Text(_resolveAppBarTitle(category, state)),
            actions: [
              if (state.order != null)
                IconButton(
                  key: const Key('payment_refresh_icon_btn'),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Segarkan status',
                  onPressed: state.isBusy
                      ? null
                      : () => context
                          .read<PaymentStatusCubit>()
                          .syncPaymentStatus(),
                ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state, category),
          bottomNavigationBar: _buildBottomBar(context, state, category),
        ),
        );
      },
    );
  }

  String _resolveAppBarTitle(
    PaymentViewCategory category,
    PaymentStatusState state,
  ) {
    switch (category) {
      case PaymentViewCategory.loading:
        return 'Status Pembayaran';
      case PaymentViewCategory.waiting:
        return 'Menunggu Pembayaran';
      case PaymentViewCategory.success:
        return 'Pembayaran Berhasil';
      case PaymentViewCategory.failedOrExpired:
        if (state.canRetryChangeMethod) return 'Pembayaran Gagal';
        return 'Status Pembayaran';
      case PaymentViewCategory.error:
        return 'Status Pembayaran';
    }
  }

  Widget _buildBody(
    BuildContext context,
    PaymentStatusState state,
    PaymentViewCategory category,
  ) {
    if (category == PaymentViewCategory.loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.inkPrimary),
              SizedBox(height: AppSpacing.md),
              Text('Memuat rincian pembayaran pesanan...'),
            ],
          ),
        ),
      );
    }

    if (category == PaymentViewCategory.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: AppColors.stateDanger,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                state.errorMessage ?? 'Pesanan tidak dapat dimuat.',
                style: AppTypography.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: () =>
                    context.read<PaymentStatusCubit>().loadOrderDetail(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final order = state.order!;

    return Column(
      children: [
        if (state.bannerMessage != null && state.bannerMessage!.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.smMd,
            ),
            color: state.isBannerError
                ? AppColors.stateDanger.withValues(alpha: 0.08)
                : AppColors.surfaceBotanicalTint,
            child: Text(
              state.bannerMessage!,
              style: AppTypography.caption.copyWith(
                color: state.isBannerError
                    ? AppColors.stateDanger
                    : AppColors.inkPrimary,
              ),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              if (category == PaymentViewCategory.waiting)
                _buildWaitingHero(state),
              if (category == PaymentViewCategory.success)
                _buildSuccessHero(order),
              if (category == PaymentViewCategory.failedOrExpired)
                _buildFailedHero(state, order),
              const SizedBox(height: AppSpacing.md),
              _OrderPaymentDetailCard(order: order),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWaitingHero(PaymentStatusState state) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBotanicalTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_outlined,
                color: AppColors.stateWarning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Menunggu Pembayaran',
                  style: AppTypography.cardTitle.copyWith(
                    color: AppColors.stateWarning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smMd),
          Text(
            'Sisa Waktu Pembayaran',
            style: AppTypography.caption,
          ),
          const SizedBox(height: 4),
          Text(
            state.formattedCountdown,
            key: const Key('payment_countdown_text'),
            style: AppTypography.pageHeading.copyWith(
              fontSize: 32,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Selesaikan pembayaran melalui Midtrans Snap dalam batas waktu 1 jam agar stok tanaman Anda tetap aman.',
            style: AppTypography.body.copyWith(
              fontSize: 13,
              color: AppColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessHero(OrderSummary order) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBotanicalTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.stateSuccess),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: AppColors.stateSuccess,
                size: 28,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Pembayaran Berhasil',
                  style: AppTypography.pageHeading.copyWith(
                    fontSize: 20,
                    color: AppColors.stateSuccess,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pesanan ${order.orderCode} telah lunas dan diteruskan ke toko untuk diproses.',
            style: AppTypography.body.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildFailedHero(PaymentStatusState state, OrderSummary order) {
    final isRetryable = state.canRetryChangeMethod;
    final isLateRefund = state.isLatePaymentPendingRefund;
    final isExpired = order.status == 'cancelled' && order.paymentStatus == 'expired';

    final title = isRetryable
        ? 'Pembayaran Ditolak'
        : isLateRefund
            ? 'Pesanan Sudah Kedaluwarsa'
            : isExpired
                ? 'Waktu Pembayaran Habis'
                : 'Pembayaran Dibatalkan';

    final message = isRetryable
        ? 'Transaksi metode sebelumnya tidak dapat diselesaikan. Pilih metode pembayaran lain melalui tombol Ubah Metode Pembayaran tanpa mengulang checkout.'
        : isLateRefund
            ? 'Pembayaran masuk setelah batas waktu 1 jam berakhir dan stok telah dilepas kembali. Status pengembalian dana dicatat sebagai Menunggu Refund.'
            : (order.cancellationReason ??
                'Pesanan dibatalkan dan stok tanaman telah dikembalikan otomatis.');

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.stateDanger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.stateDanger),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline,
                color: AppColors.stateDanger,
                size: 26,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.cardTitle.copyWith(
                    fontSize: 17,
                    color: AppColors.stateDanger,
                  ),
                ),
              ),
            ],
          ),
          if (isRetryable) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Sisa waktu pesanan: ${state.formattedCountdown}',
              key: const Key('payment_failed_countdown_text'),
              style: AppTypography.price.copyWith(
                fontSize: 14,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: AppTypography.body.copyWith(fontSize: 13.5),
          ),
          if (isLateRefund) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Status Refund: Menunggu Refund',
              style: AppTypography.cardTitle.copyWith(
                fontSize: 13,
                color: AppColors.stateWarning,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _buildBottomBar(
    BuildContext context,
    PaymentStatusState state,
    PaymentViewCategory category,
  ) {
    if (category == PaymentViewCategory.loading ||
        category == PaymentViewCategory.error) {
      return null;
    }

    final cubit = context.read<PaymentStatusCubit>();

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        decoration: const BoxDecoration(
          color: AppColors.canvasBg,
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (category == PaymentViewCategory.waiting) ...[
              ElevatedButton(
                key: const Key('payment_pay_now_btn'),
                onPressed: state.isBusy ? null : cubit.openPayment,
                child: Text(
                  state.isRequestingToken
                      ? 'Menyiapkan Midtrans Snap...'
                      : 'Bayar via Midtrans Snap',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                key: const Key('payment_sync_btn'),
                onPressed: state.isBusy ? null : cubit.syncPaymentStatus,
                child: Text(
                  state.isSyncing
                      ? 'Memeriksa Status...'
                      : 'Periksa Status Pembayaran',
                ),
              ),
            ] else if (category == PaymentViewCategory.success) ...[
              ElevatedButton(
                key: const Key('payment_success_orders_btn'),
                onPressed: widget.onViewOrders,
                child: const Text('Lihat Pesanan Saya'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                key: const Key('payment_success_home_btn'),
                onPressed: widget.onBackHome,
                child: const Text('Kembali ke Beranda'),
              ),
            ] else if (state.canRetryChangeMethod) ...[
              ElevatedButton(
                key: const Key('payment_change_method_btn'),
                onPressed: state.isBusy ? null : cubit.openPayment,
                child: Text(
                  state.isRequestingToken
                      ? 'Menyiapkan Metode Baru...'
                      : 'Ubah Metode Pembayaran',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                key: const Key('payment_sync_btn'),
                onPressed: state.isBusy ? null : cubit.syncPaymentStatus,
                child: Text(
                  state.isSyncing
                      ? 'Memeriksa Status...'
                      : 'Periksa Status Pembayaran',
                ),
              ),
            ] else ...[
              ElevatedButton(
                key: const Key('payment_failed_explore_btn'),
                onPressed: widget.onExplore,
                child: const Text('Lihat Katalog Tanaman'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                key: const Key('payment_failed_home_btn'),
                onPressed: widget.onBackHome,
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderPaymentDetailCard extends StatelessWidget {
  const _OrderPaymentDetailCard({required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final isPickup =
        order.fulfillmentMethod == FulfillmentMethod.pickup.apiValue;
    final deliveryLabel = isPickup
        ? 'Ambil di Toko (Rp0 ongkir & kemasan)'
        : 'Ekspedisi ${order.courierName ?? ''} ${order.courierService ?? ''}'
            .trim();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rincian Pesanan', style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.smMd),
          _detailRow('Kode Pesanan', order.orderCode),
          const SizedBox(height: AppSpacing.xs),
          _detailRow('Pengantaran', deliveryLabel),
          if (order.paymentType != null &&
              order.paymentType!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            _detailRow(
              'Metode Bayar',
              order.paymentType!.replaceAll('_', ' ').toUpperCase(),
            ),
          ],
          const Divider(height: AppSpacing.lg, color: AppColors.borderSubtle),
          _detailRow(
            'Total Tagihan',
            formatRupiah(order.totalAmount),
            valueStyle: AppTypography.price.copyWith(
              fontSize: 16,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
    String label,
    String value, {
    TextStyle? valueStyle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: AppTypography.body.copyWith(
              fontSize: 13,
              color: AppColors.inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: valueStyle ??
                AppTypography.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}
