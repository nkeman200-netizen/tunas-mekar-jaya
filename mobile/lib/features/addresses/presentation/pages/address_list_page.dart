import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/widgets/address_card.dart';

class AddressListPage extends StatelessWidget {
  const AddressListPage({
    required this.onAddAddress,
    required this.onEditAddress,
    this.onBack,
    super.key,
  });

  final VoidCallback onAddAddress;
  final ValueChanged<UserAddress> onEditAddress;
  final VoidCallback? onBack;

  Future<void> _confirmDelete(BuildContext context, UserAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Alamat'),
        content: Text(
          address.isDefault
              ? 'Alamat utama ini akan dihapus. Jika masih ada alamat lain, alamat terbaru akan otomatis menjadi utama.'
              : 'Apakah Anda yakin ingin menghapus alamat "${address.label ?? address.recipientName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.stateDanger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<AddressListCubit>().deleteAddress(address.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddressListCubit, AddressListState>(
      listenWhen: (previous, current) =>
          current is AddressListLoaded &&
          current.mutationFailure != null &&
          previous != current,
      listener: (context, state) {
        if (state is AddressListLoaded && state.mutationFailure != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.mutationFailure!.message)),
          );
        }
      },
      builder: (context, state) {
        final loaded = state is AddressListLoaded ? state : null;
        final quotaCount = loaded?.addresses.length ?? 0;
        final isAtMax = loaded?.isAtMaxLimit ?? false;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Buku Alamat'),
            actions: [
              if (loaded != null)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.screenMargin),
                  child: Center(
                    child: Text(
                      '$quotaCount / 10',
                      style: AppTypography.tabularMeta.copyWith(
                        color: isAtMax ? AppColors.stateWarning : AppColors.inkSecondary,
                      ),
                    ),
                  ),
                ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state),
          bottomNavigationBar: (loaded == null || loaded.addresses.isEmpty)
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    decoration: const BoxDecoration(
                      color: AppColors.canvasBg,
                      border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isAtMax) ...[
                          Text(
                            'Batas maksimal 10 alamat tercapai. Hapus alamat lama untuk menambah baru.',
                            style: AppTypography.caption.copyWith(color: AppColors.stateWarning),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            key: const Key('address_list_add_btn'),
                            onPressed: (isAtMax || loaded.mutatingAddressId != null)
                                ? null
                                : onAddAddress,
                            child: const Text('+ Tambah Alamat Baru'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AddressListState state) {
    switch (state) {
      case AddressListInitial():
      case AddressListLoading():
        return const Center(child: CircularProgressIndicator());
      case AddressListFailure(:final failure):
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  failure.message,
                  style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: () => context.read<AddressListCubit>().loadAddresses(),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        );
      case AddressListLoaded(:final addresses, :final mutatingAddressId):
        if (addresses.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 40,
                    color: AppColors.stateSuccess,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text('Belum Ada Alamat Tersimpan', style: AppTypography.sectionHeader),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Tambahkan alamat pengiriman agar proses checkout tanaman lebih cepat.',
                    style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    key: const Key('address_list_empty_add_btn'),
                    onPressed: onAddAddress,
                    child: const Text('Tambah Alamat Pertama'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => context.read<AddressListCubit>().loadAddresses(),
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            itemCount: addresses.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final address = addresses[index];
              final isMutating = mutatingAddressId == address.id;
              final hasActiveMutation = mutatingAddressId != null;
              return AddressCard(
                address: address,
                isMutating: isMutating,
                actionsLocked: hasActiveMutation,
                onSetDefault: address.isDefault
                    ? null
                    : () => context.read<AddressListCubit>().setDefaultAddress(address.id),
                onEdit: () => onEditAddress(address),
                onDelete: () => _confirmDelete(context, address),
              );
            },
          ),
        );
    }
  }
}
