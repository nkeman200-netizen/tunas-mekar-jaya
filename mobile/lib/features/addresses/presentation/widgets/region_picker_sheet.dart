import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';

class RegionPickerSheet extends StatefulWidget {
  const RegionPickerSheet({
    required this.title,
    required this.items,
    required this.isLoading,
    required this.failure,
    required this.onRetry,
    this.selectedId,
    super.key,
  });

  final String title;
  final List<RegionItem> items;
  final bool isLoading;
  final AppFailure? failure;
  final VoidCallback onRetry;
  final int? selectedId;

  @override
  State<RegionPickerSheet> createState() => _RegionPickerSheetState();
}

class _RegionPickerSheetState extends State<RegionPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.trim().isEmpty
        ? widget.items
        : widget.items
            .where((item) =>
                item.name.toLowerCase().contains(_query.trim().toLowerCase()))
            .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.screenMargin,
          right: AppSpacing.screenMargin,
          top: AppSpacing.md,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: SizedBox(
          height: 440,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.title, style: AppTypography.sectionHeader)),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Cari wilayah...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: AppSpacing.smMd),
              Expanded(
                child: _buildBody(filtered),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(List<RegionItem> filtered) {
    if (widget.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (widget.failure != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.failure!.message,
              style: AppTypography.body.copyWith(color: AppColors.stateDanger),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.smMd),
            OutlinedButton(
              onPressed: widget.onRetry,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'Wilayah tidak ditemukan.',
          style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
        ),
      );
    }

    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.borderSubtle),
      itemBuilder: (context, index) {
        final item = filtered[index];
        final isSelected = item.id == widget.selectedId;
        return ListTile(
          minTileHeight: AppSpacing.minTapTarget,
          title: Text(
            item.name,
            style: AppTypography.body.copyWith(
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? AppColors.brandSecondary : AppColors.inkPrimary,
            ),
          ),
          trailing: isSelected
              ? const Icon(Icons.check, color: AppColors.brandSecondary)
              : null,
          onTap: () => Navigator.of(context).pop(item),
        );
      },
    );
  }
}
