import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/core/utils/currency_formatter.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/cubit/owner_vouchers_cubit.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/widgets/voucher_form_dialog.dart';

class AdminOwnerVouchersPage extends StatefulWidget {
  const AdminOwnerVouchersPage({
    required this.onBack,
    super.key,
  });

  final VoidCallback onBack;

  @override
  State<AdminOwnerVouchersPage> createState() => _AdminOwnerVouchersPageState();
}

class _AdminOwnerVouchersPageState extends State<AdminOwnerVouchersPage> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateDialog(OwnerVouchersCubit cubit) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VoucherFormDialog(
        onSubmit: cubit.createVoucher,
      ),
    );
  }

  Future<void> _openEditDialog(
    OwnerVouchersCubit cubit,
    OwnerVoucher voucher,
  ) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VoucherFormDialog(
        initial: voucher,
        onSubmit: (input) => cubit.updateVoucher(voucher.id, input),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Kelola Voucher'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: TextButton.icon(
              key: const Key('owner_vouchers_add_btn'),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
              ),
              onPressed: () =>
                  _openCreateDialog(context.read<OwnerVouchersCubit>()),
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<OwnerVouchersCubit, OwnerVouchersState>(
        listener: (context, state) {
          if (state.loadFailure != null && state.items.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.loadFailure!.message)),
            );
            context.read<OwnerVouchersCubit>().clearFeedback();
          } else if (state.actionFailure != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionFailure!.message)),
            );
            context.read<OwnerVouchersCubit>().clearFeedback();
          } else if (state.actionNotice != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionNotice!)),
            );
            context.read<OwnerVouchersCubit>().clearFeedback();
          }
        },
        builder: (context, state) {
          final cubit = context.read<OwnerVouchersCubit>();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.smMd,
                  AppSpacing.screenMargin,
                  AppSpacing.sm,
                ),
                child: TextField(
                  key: const Key('owner_vouchers_search_field'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  maxLength: 100,
                  onSubmitted: cubit.setSearchQuery,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Cari kode atau nama voucher...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus Pencarian',
                            onPressed: () {
                              _searchController.clear();
                              cubit.setSearchQuery('');
                              setState(() {});
                            },
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    for (final filter in OwnerVoucherFilter.values) ...[
                      ChoiceChip(
                        key: Key('owner_vouchers_filter_${filter.apiValue}'),
                        label: Text(filter.label),
                        selected: state.filter == filter,
                        onSelected: (_) => cubit.setFilter(filter),
                      ),
                      if (filter != OwnerVoucherFilter.values.last)
                        const SizedBox(width: AppSpacing.sm),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state, cubit)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    OwnerVouchersState state,
    OwnerVouchersCubit cubit,
  ) {
    if (state.status == OwnerVouchersStatus.initial ||
        (state.status == OwnerVouchersStatus.loading && state.items.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.status == OwnerVouchersStatus.error && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure?.message ?? 'Gagal memuat daftar voucher.',
                style: AppTypography.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: () => cubit.loadVouchers(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => cubit.loadVouchers(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          children: [
            const SizedBox(height: AppSpacing.xl),
            const Icon(
              Icons.confirmation_number_outlined,
              size: 48,
              color: AppColors.inkSecondary,
            ),
            const SizedBox(height: AppSpacing.smMd),
            Text(
              'Belum ada voucher pada filter ini.',
              style: AppTypography.cardTitle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Tambahkan voucher promo toko untuk mendorong pembelian pelanggan.',
              style: AppTypography.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => cubit.loadVouchers(),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: OutlinedButton(
                onPressed: state.isLoadingMore ? null : cubit.loadMore,
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Muat Lebih Banyak'),
              ),
            );
          }

          final voucher = state.items[index];
          final isToggling = state.togglingIds.contains(voucher.id);
          return _OwnerVoucherCard(
            voucher: voucher,
            isToggling: isToggling,
            onEdit: () => _openEditDialog(cubit, voucher),
            onToggle: () => cubit.toggleVoucher(voucher),
          );
        },
      ),
    );
  }
}

class _OwnerVoucherCard extends StatelessWidget {
  const _OwnerVoucherCard({
    required this.voucher,
    required this.isToggling,
    required this.onEdit,
    required this.onToggle,
  });

  final OwnerVoucher voucher;
  final bool isToggling;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  String _formatDate(DateTime utc) {
    final dt = utc.toLocal();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = voucher.isExpired
        ? 'Kedaluwarsa'
        : (voucher.isActive ? 'Aktif' : 'Nonaktif');
    final statusColor = voucher.isExpired
        ? AppColors.stateDanger
        : (voucher.isActive ? AppColors.stateSuccess : AppColors.inkSecondary);

    final discountSummary = voucher.discountType == VoucherDiscountType.fixed
        ? formatRupiah(voucher.discountValue)
        : (voucher.maxDiscountAmount != null
            ? '${voucher.discountValue}% • Maks ${formatRupiah(voucher.maxDiscountAmount!)}'
            : '${voucher.discountValue}%');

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
                child: Text(
                  voucher.code,
                  style: AppTypography.cardTitle.copyWith(
                    letterSpacing: 0.6,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: voucher.isExpired
                      ? AppColors.surfaceWarmPaper
                      : (voucher.isActive
                          ? AppColors.surfaceBotanicalTint
                          : AppColors.surfaceWarmPaper),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  statusLabel,
                  style: AppTypography.caption.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(voucher.name, style: AppTypography.body),
          if (voucher.description != null && voucher.description!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(voucher.description!, style: AppTypography.caption),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Potongan', style: AppTypography.caption),
                    Text(
                      discountSummary,
                      style: AppTypography.price.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Kuota Terpakai', style: AppTypography.caption),
                  Text(
                    '${voucher.usedCount} / ${voucher.quota}',
                    style: AppTypography.tabularMeta.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Min. Belanja: ${formatRupiah(voucher.minPurchase)}',
                style: AppTypography.tabularMeta.copyWith(fontSize: 12),
              ),
              Text(
                'Periode: ${_formatDate(voucher.startsAt)} - ${_formatDate(voucher.expiresAt)}',
                style: AppTypography.tabularMeta.copyWith(fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('voucher_edit_btn_${voucher.id}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(88, 44),
                  ),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton(
                  key: Key('voucher_toggle_btn_${voucher.id}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(88, 44),
                    foregroundColor: voucher.isActive
                        ? AppColors.inkSecondary
                        : AppColors.stateSuccess,
                  ),
                  onPressed: isToggling ? null : onToggle,
                  child: isToggling
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(voucher.isActive ? 'Nonaktifkan' : 'Aktifkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
