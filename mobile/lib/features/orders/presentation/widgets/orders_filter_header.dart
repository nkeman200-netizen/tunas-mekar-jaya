import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

class OrderTabItem<T> {
  const OrderTabItem({required this.value, required this.label});

  final T value;
  final String label;
}

class OrdersFilterHeader<T> extends StatelessWidget {
  const OrdersFilterHeader({
    required this.tabs,
    required this.selectedTab,
    required this.onSelectTab,
    required this.searchController,
    required this.searchHint,
    required this.onSubmitSearch,
    required this.onClearSearch,
    super.key,
  });

  final List<OrderTabItem<T>> tabs;
  final T selectedTab;
  final ValueChanged<T> onSelectTab;
  final TextEditingController searchController;
  final String searchHint;
  final ValueChanged<String> onSubmitSearch;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.canvasBg,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.smMd,
        AppSpacing.screenMargin,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: searchController,
            builder: (context, value, _) {
              return TextField(
                controller: searchController,
                maxLength: 100,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmitSearch,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: searchHint,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed: onClearSearch,
                          icon: const Icon(Icons.close, size: 18),
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.smMd,
                    vertical: AppSpacing.smMd,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.smMd),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in tabs) ...[
                  _TabChip(
                    label: item.label,
                    selected: item.value == selectedTab,
                    onTap: () => onSelectTab(item.value),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Material(
        color: selected ? AppColors.brandPrimary : AppColors.surfaceWarmPaper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
          side: BorderSide(
            color: selected ? AppColors.brandPrimary : AppColors.borderSubtle,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            child: Center(
              child: Text(
                label,
                style: AppTypography.body.copyWith(
                  color: selected ? AppColors.canvasBg : AppColors.inkPrimary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
