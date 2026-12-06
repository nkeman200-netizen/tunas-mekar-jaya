import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_state.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/widgets/checkout_sheets.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/widgets/checkout_summary_card.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    required this.onBack,
    required this.onAddAddress,
    required this.onOrderCreated,
    super.key,
  });

  final VoidCallback onBack;
  final Future<bool> Function() onAddAddress;
  final ValueChanged<OrderSummary> onOrderCreated;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final TextEditingController _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CheckoutCubit, CheckoutState>(
      listenWhen: (prev, curr) => prev.handlingNotes != curr.handlingNotes,
      listener: (_, state) {
        if (_notesController.text != state.handlingNotes) {
          _notesController.text = state.handlingNotes;
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: state.isSubmitting ? null : widget.onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Checkout'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              if (state.submitFailure != null) ...[
                _CheckoutErrorBanner(
                  message: state.submitFailure!.message,
                  onDismiss: () =>
                      context.read<CheckoutCubit>().clearSubmitFailure(),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _FulfillmentToggle(
                method: state.fulfillmentMethod,
                onChanged: state.isSubmitting
                    ? null
                    : (m) =>
                        context.read<CheckoutCubit>().setFulfillmentMethod(m),
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.fulfillmentMethod == FulfillmentMethod.expedition) ...[
                _AddressSection(
                  state: state,
                  onPickAddress: state.isSubmitting
                      ? null
                      : () => showAddressPickerSheet(
                            context: context,
                            addresses: state.addresses,
                            selectedAddress: state.selectedAddress,
                            onSelect: (addr) => context
                                .read<CheckoutCubit>()
                                .selectAddress(addr),
                            onAddAddress: () async {
                              final saved = await widget.onAddAddress();
                              if (saved && context.mounted) {
                                await context
                                    .read<CheckoutCubit>()
                                    .reloadAddresses();
                              }
                            },
                          ),
                  onAddAddress: state.isSubmitting
                      ? null
                      : () async {
                          final saved = await widget.onAddAddress();
                          if (saved && context.mounted) {
                            await context
                                .read<CheckoutCubit>()
                                .reloadAddresses();
                          }
                        },
                  onRetry: state.isSubmitting
                      ? null
                      : () => context.read<CheckoutCubit>().reloadAddresses(),
                ),
                const SizedBox(height: AppSpacing.md),
                _CourierSection(
                  state: state,
                  onPickCourier: state.isSubmitting
                      ? null
                      : () {
                          final rates = state.shippingRates?.rates ?? const [];
                          if (rates.isEmpty) {
                            return;
                          }
                          showCourierPickerSheet(
                            context: context,
                            rates: rates,
                            selectedRate: state.selectedRate,
                            onSelect: (rate) => context
                                .read<CheckoutCubit>()
                                .selectShippingRate(rate),
                          );
                        },
                  onRetryRates:
                      state.isSubmitting || state.selectedAddress == null
                          ? null
                          : () => context
                              .read<CheckoutCubit>()
                              .loadShippingRatesFor(state.selectedAddress!),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBotanicalTint,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ambil di Toko Tunas Mekar Jaya',
                          style: AppTypography.cardTitle),
                      const SizedBox(height: 4),
                      Text(
                        'Bebas ongkos kirim dan bebas biaya kemasan protektif (Rp0). Tanaman disiapkan setelah pembayaran terverifikasi.',
                        style: AppTypography.body.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _OrderItemsSection(items: state.args.items),
              const SizedBox(height: AppSpacing.md),
              Text('Catatan Penanganan Khusus', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('checkout_handling_notes_input'),
                controller: _notesController,
                maxLength: 255,
                maxLines: 2,
                enabled: !state.isSubmitting,
                decoration: InputDecoration(
                  hintText: state.fulfillmentMethod == FulfillmentMethod.expedition
                      ? 'Opsional (jika dikosongkan, memakai catatan default alamat)'
                      : 'Contoh: Diambil sore pukul 16.00',
                ),
                onChanged: (v) =>
                    context.read<CheckoutCubit>().updateHandlingNotes(v),
              ),
              const SizedBox(height: AppSpacing.smMd),
              CheckoutSummaryCard(state: state),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              decoration: const BoxDecoration(
                color: AppColors.canvasBg,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: ElevatedButton(
                key: const Key('checkout_submit_btn'),
                onPressed: !state.canSubmit
                    ? null
                    : () async {
                        final order =
                            await context.read<CheckoutCubit>().submitOrder();
                        if (order != null && context.mounted) {
                          widget.onOrderCreated(order);
                        }
                      },
                child: state.isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.canvasBg,
                        ),
                      )
                    : Text(
                        state.fulfillmentMethod == FulfillmentMethod.expedition &&
                                !state.isProtectiveFeeKnown
                            ? 'Buat Pesanan • Menunggu Ongkir'
                            : 'Buat Pesanan • ${formatRupiah(state.totalAmount)}',
                        style: AppTypography.price.copyWith(
                          color: AppColors.canvasBg,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FulfillmentToggle extends StatelessWidget {
  const _FulfillmentToggle({
    required this.method,
    required this.onChanged,
  });

  final FulfillmentMethod method;
  final ValueChanged<FulfillmentMethod>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentItem(
              key: const Key('checkout_method_expedition'),
              label: 'Pengiriman Ekspedisi',
              selected: method == FulfillmentMethod.expedition,
              onTap: onChanged == null
                  ? null
                  : () => onChanged!(FulfillmentMethod.expedition),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _SegmentItem(
              key: const Key('checkout_method_pickup'),
              label: 'Ambil di Toko',
              selected: method == FulfillmentMethod.pickup,
              onTap: onChanged == null
                  ? null
                  : () => onChanged!(FulfillmentMethod.pickup),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Material(
        color: selected ? AppColors.brandPrimary : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
          child: Center(
            child: Text(
              label,
              style: AppTypography.body.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.canvasBg : AppColors.inkPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddressSection extends StatelessWidget {
  const _AddressSection({
    required this.state,
    required this.onPickAddress,
    required this.onAddAddress,
    required this.onRetry,
  });

  final CheckoutState state;
  final VoidCallback? onPickAddress;
  final VoidCallback? onAddAddress;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: state.isLoadingAddresses
          ? const LinearProgressIndicator()
          : state.addressFailure != null
              ? Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.addressFailure!.message,
                        style: AppTypography.body
                            .copyWith(color: AppColors.stateDanger),
                      ),
                    ),
                    TextButton(onPressed: onRetry, child: const Text('Coba Lagi')),
                  ],
                )
              : state.selectedAddress == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Belum Ada Alamat Pengiriman',
                            style: AppTypography.cardTitle),
                        const SizedBox(height: 4),
                        Text(
                          'Tambahkan alamat pengiriman kecamatan tujuan untuk menghitung ongkos kirim.',
                          style: AppTypography.caption,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          key: const Key('checkout_add_address_btn'),
                          onPressed: onAddAddress,
                          icon: const Icon(Icons.add),
                          label: const Text('Tambah Alamat'),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Alamat Pengiriman',
                                  style: AppTypography.cardTitle),
                            ),
                            TextButton(
                              key: const Key('checkout_change_address_btn'),
                              onPressed: onPickAddress,
                              child: const Text('Ubah'),
                            ),
                          ],
                        ),
                        Text(
                          '${state.selectedAddress!.recipientName} (${state.selectedAddress!.recipientPhone})',
                          style: AppTypography.body
                              .copyWith(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${state.selectedAddress!.fullAddress}, ${state.selectedAddress!.regionSummary}',
                          style: AppTypography.body.copyWith(
                            fontSize: 13,
                            color: AppColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _CourierSection extends StatelessWidget {
  const _CourierSection({
    required this.state,
    required this.onPickCourier,
    required this.onRetryRates,
  });

  final CheckoutState state;
  final VoidCallback? onPickCourier;
  final VoidCallback? onRetryRates;

  @override
  Widget build(BuildContext context) {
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
          Row(
            children: [
              Expanded(
                child: Text('Kurir Ekspedisi', style: AppTypography.cardTitle),
              ),
              if (state.shippingRates != null &&
                  state.shippingRates!.rates.isNotEmpty)
                TextButton(
                  key: const Key('checkout_change_courier_btn'),
                  onPressed: onPickCourier,
                  child: const Text('Ubah Kurir'),
                ),
            ],
          ),
          if (state.selectedAddress == null)
            Text(
              'Pilih alamat pengiriman terlebih dahulu untuk memuat tarif kurir.',
              style: AppTypography.caption,
            )
          else if (state.isLoadingRates)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: LinearProgressIndicator(),
            )
          else if (state.shippingFailure != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    state.shippingFailure!.message,
                    style:
                        AppTypography.body.copyWith(color: AppColors.stateDanger),
                  ),
                ),
                TextButton(
                  key: const Key('checkout_retry_rates_btn'),
                  onPressed: onRetryRates,
                  child: const Text('Muat Ulang Ongkir'),
                ),
              ],
            )
          else if (state.selectedRate != null)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.selectedRate!.courierName} - ${state.selectedRate!.service}',
                        style: AppTypography.body
                            .copyWith(fontWeight: FontWeight.w500),
                      ),
                      if (state.selectedRate!.etd.isNotEmpty)
                        Text(
                          'Estimasi: ${state.selectedRate!.etd}',
                          style: AppTypography.caption,
                        ),
                    ],
                  ),
                ),
                Text(
                  formatRupiah(state.selectedRate!.cost),
                  style: AppTypography.price.copyWith(fontSize: 14),
                ),
              ],
            )
          else
            Text('Belum ada layanan kurir tersedia.',
                style: AppTypography.caption),
        ],
      ),
    );
  }
}

class _OrderItemsSection extends StatelessWidget {
  const _OrderItemsSection({required this.items});

  final List<CheckoutLineItem> items;

  @override
  Widget build(BuildContext context) {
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
          Text('Daftar Produk (${items.length})',
              style: AppTypography.cardTitle),
          const SizedBox(height: AppSpacing.smMd),
          for (var i = 0; i < items.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].productName,
                        style: AppTypography.body
                            .copyWith(fontWeight: FontWeight.w500),
                      ),
                      Text(
                        '${items[i].quantity} x ${formatRupiah(items[i].unitPrice)}',
                        style: AppTypography.price.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                      if (items[i].butuhKemasanProtektif)
                        Text(
                          'Butuh Kemasan Protektif',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.stateSuccess,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  formatRupiah(items[i].lineSubtotal),
                  style: AppTypography.price.copyWith(fontSize: 14),
                ),
              ],
            ),
            if (i < items.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Divider(height: 1, color: AppColors.borderSubtle),
              ),
          ],
        ],
      ),
    );
  }
}

class _CheckoutErrorBanner extends StatelessWidget {
  const _CheckoutErrorBanner({
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
        border: Border.all(color: AppColors.stateDanger),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.stateDanger),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body.copyWith(
                color: AppColors.stateDanger,
                fontSize: 13,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
