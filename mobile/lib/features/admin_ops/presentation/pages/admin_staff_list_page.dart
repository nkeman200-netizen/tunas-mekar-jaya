import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_state.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_staff_card.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_staff_dialog.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_staff_filter_bar.dart';

class AdminStaffListPage extends StatefulWidget {
  const AdminStaffListPage({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  State<AdminStaffListPage> createState() => _AdminStaffListPageState();
}

class _AdminStaffListPageState extends State<AdminStaffListPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateDialog(BuildContext context) async {
    final result = await showAdminStaffDialog(context);
    if (result != null && result.password != null && context.mounted) {
      await context.read<AdminStaffCubit>().createStaff(
            name: result.name,
            email: result.email,
            phone: result.phone,
            password: result.password!,
          );
    }
  }

  Future<bool> _confirmDeactivate(BuildContext context, AdminStaffUser staff) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nonaktifkan Akun Karyawan'),
        content: Text(
          'Menonaktifkan "${staff.name}" akan langsung mencabut seluruh sesi login aktif karyawan tersebut seketika.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.stateDanger),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _openEditDialog(BuildContext context, AdminStaffUser staff) async {
    final result = await showAdminStaffDialog(context, initial: staff);
    if (result == null || !context.mounted) return;
    if (staff.isActive && !result.isActive) {
      final ok = await _confirmDeactivate(context, staff);
      if (!ok || !context.mounted) return;
    }
    await context.read<AdminStaffCubit>().updateStaff(
          staff.id,
          name: result.name,
          phone: result.phone,
          isActive: result.isActive,
          password: result.password,
        );
  }

  Future<void> _handleToggleStatus(BuildContext context, AdminStaffUser staff) async {
    if (staff.isActive) {
      final ok = await _confirmDeactivate(context, staff);
      if (!ok || !context.mounted) return;
    }
    await context.read<AdminStaffCubit>().toggleStaffStatus(staff);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminStaffCubit, AdminStaffState>(
      listenWhen: (prev, curr) =>
          (curr.mutationFailure != null && prev.mutationFailure != curr.mutationFailure) ||
          (curr.mutationNotice != null && prev.mutationNotice != curr.mutationNotice),
      listener: (context, state) {
        final msg = state.mutationFailure?.message ?? state.mutationNotice;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          context.read<AdminStaffCubit>().clearMutationFeedback();
        }
      },
      builder: (context, state) {
        final isFiltered = state.search.trim().isNotEmpty || state.statusFilter != 'all';
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Akun Karyawan'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: Column(
            children: [
              AdminStaffFilterBar(
                searchController: _searchCtrl,
                statusFilter: state.statusFilter,
                onSearchSubmitted: (v) => context.read<AdminStaffCubit>().setSearch(v),
                onClearSearch: () {
                  _searchCtrl.clear();
                  context.read<AdminStaffCubit>().setSearch('');
                },
                onStatusChanged: (code) =>
                    context.read<AdminStaffCubit>().setStatusFilter(code),
              ),
              Expanded(child: _buildBody(context, state, isFiltered: isFiltered)),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              decoration: const BoxDecoration(
                color: AppColors.canvasBg,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('admin_staff_add_btn'),
                  onPressed: state.isBusy ? null : () => _openCreateDialog(context),
                  child: const Text('+ Tambah Karyawan Baru'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AdminStaffState state, {required bool isFiltered}) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.loadFailure != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(state.loadFailure!.message, style: AppTypography.body.copyWith(color: AppColors.stateDanger), textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(onPressed: () => context.read<AdminStaffCubit>().loadStaff(), child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }
    if (state.staffList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.group_outlined, size: 40, color: AppColors.inkSecondary),
              const SizedBox(height: AppSpacing.md),
              Text(isFiltered ? 'Tidak Ada Karyawan yang Cocok' : 'Belum Ada Akun Karyawan', style: AppTypography.sectionHeader),
              if (isFiltered) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: () {
                    _searchCtrl.clear();
                    context.read<AdminStaffCubit>().resetFilters();
                  },
                  child: const Text('Reset Filter'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<AdminStaffCubit>().loadStaff(),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.staffList.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          final staff = state.staffList[index];
          return AdminStaffCard(
            staff: staff,
            isMutating: state.mutatingStaffId == staff.id,
            actionsLocked: state.isBusy,
            onEdit: () => _openEditDialog(context, staff),
            onToggleStatus: () => _handleToggleStatus(context, staff),
          );
        },
      ),
    );
  }
}
