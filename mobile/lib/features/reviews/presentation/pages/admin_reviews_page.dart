import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/admin_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/widgets/review_shared_widgets.dart';

class AdminReviewsPage extends StatefulWidget {
  const AdminReviewsPage({
    required this.isOwner,
    required this.onBack,
    super.key,
  });

  final bool isOwner;
  final VoidCallback onBack;

  @override
  State<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends State<AdminReviewsPage> {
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

  Future<void> _showHideDialog(
    BuildContext context,
    AdminReviewsCubit cubit,
    AdminReviewItem review,
  ) async {
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (_) => _HideReasonDialog(customerName: review.customer.name),
    );

    if (confirmedReason != null && mounted) {
      await cubit.moderateVisibility(
        reviewId: review.id,
        isHidden: true,
        hiddenReason: confirmedReason,
      );
    }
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
        title: const Text('Moderasi Ulasan'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<AdminReviewsCubit, AdminReviewsState>(
        listener: (context, state) {
          if (state.loadFailure != null && state.items.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.loadFailure!.message)),
            );
            context.read<AdminReviewsCubit>().clearFeedback();
          } else if (state.actionFailure != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionFailure!.message)),
            );
            context.read<AdminReviewsCubit>().clearFeedback();
          } else if (state.actionNotice != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionNotice!)),
            );
            context.read<AdminReviewsCubit>().clearFeedback();
          }
        },
        builder: (context, state) {
          final cubit = context.read<AdminReviewsCubit>();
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
                  key: const Key('admin_reviews_search_field'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  maxLength: 100,
                  onSubmitted: cubit.setSearchQuery,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Cari komentar, produk, kode order, atau pembeli...',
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
                  onChanged: (_) => setState(() {}),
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
                    _filterChip(
                      label: 'Semua',
                      filter: AdminReviewVisibilityFilter.all,
                      current: state.visibilityFilter,
                      onSelected: cubit.setVisibilityFilter,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _filterChip(
                      label: 'Tampil',
                      filter: AdminReviewVisibilityFilter.visible,
                      current: state.visibilityFilter,
                      onSelected: cubit.setVisibilityFilter,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _filterChip(
                      label: 'Disembunyikan',
                      filter: AdminReviewVisibilityFilter.hidden,
                      current: state.visibilityFilter,
                      onSelected: cubit.setVisibilityFilter,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildList(context, state, cubit)),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required AdminReviewVisibilityFilter filter,
    required AdminReviewVisibilityFilter current,
    required ValueChanged<AdminReviewVisibilityFilter> onSelected,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: filter == current,
      onSelected: (_) => onSelected(filter),
    );
  }

  Widget _buildList(
    BuildContext context,
    AdminReviewsState state,
    AdminReviewsCubit cubit,
  ) {
    if (state.status == AdminReviewsStatus.initial ||
        (state.status == AdminReviewsStatus.loading && state.items.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.status == AdminReviewsStatus.error && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure?.message ?? 'Gagal memuat daftar ulasan.',
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () => cubit.loadReviews(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'Belum ada ulasan pembeli pada filter ini.',
            style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => cubit.loadReviews(showLoading: false),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smMd),
        itemBuilder: (context, index) {
          if (index < state.items.length) {
            final review = state.items[index];
            return AdminReviewCard(
              review: review,
              isOwner: widget.isOwner,
              isMutating: state.moderatingIds.contains(review.id),
              onHidePressed: () => _showHideDialog(context, cubit, review),
              onUnhidePressed: () => cubit.moderateVisibility(
                reviewId: review.id,
                isHidden: false,
              ),
            );
          }
          if (state.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 48),
              ),
              onPressed: () => cubit.loadMore(),
              child: const Text('Muat Lebih Banyak'),
            ),
          );
        },
      ),
    );
  }
}

class _HideReasonDialog extends StatefulWidget {
  const _HideReasonDialog({required this.customerName});

  final String customerName;

  @override
  State<_HideReasonDialog> createState() => _HideReasonDialogState();
}

class _HideReasonDialogState extends State<_HideReasonDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: const Text('Sembunyikan Ulasan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Masukkan alasan moderasi untuk menyembunyikan ulasan ${widget.customerName} dari etalase publik.',
            style: AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.smMd),
          TextField(
            key: const Key('admin_hide_reason_field'),
            controller: _controller,
            maxLines: 3,
            maxLength: 255,
            decoration: InputDecoration(
              hintText: 'Contoh: Mengandung tautan spam eksternal',
              errorText: _errorText,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () {
            final collapsed =
                _controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');
            final runeCount = collapsed.runes.length;
            if (runeCount < 5) {
              setState(() {
                _errorText = 'Minimal 5 karakter untuk alasan moderasi.';
              });
              return;
            }
            if (runeCount > 255) {
              setState(() {
                _errorText = 'Maksimal 255 karakter.';
              });
              return;
            }
            Navigator.of(context).pop(collapsed);
          },
          child: const Text('Konfirmasi'),
        ),
      ],
    );
  }
}
