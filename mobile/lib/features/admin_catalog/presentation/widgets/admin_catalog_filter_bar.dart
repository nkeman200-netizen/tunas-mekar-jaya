import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';

class AdminCatalogFilterBar extends StatelessWidget {
  const AdminCatalogFilterBar({
    required this.searchController,
    required this.selectedStatus,
    required this.lowStockOnly,
    required this.onSearchSubmitted,
    required this.onClearSearch,
    required this.onStatusChanged,
    required this.onToggleLowStock,
    super.key,
  });

  final TextEditingController searchController;
  final String selectedStatus;
  final bool lowStockOnly;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onToggleLowStock;

  static const List<({String code, String label})> _statusTabs = [
    (code: 'all', label: 'Semua'),
    (code: 'active', label: 'Aktif'),
    (code: 'inactive', label: 'Nonaktif'),
    (code: 'archived', label: 'Arsip'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.smMd,
            AppSpacing.screenMargin,
            AppSpacing.xs,
          ),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: searchController,
            builder: (context, value, _) {
              return TextField(
                controller: searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: onSearchSubmitted,
                decoration: InputDecoration(
                  hintText: 'Cari nama tanaman atau produk...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: onClearSearch,
                          icon: const Icon(Icons.close),
                        )
                      : null,
                ),
              );
            },
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            children: [
              for (final tab in _statusTabs) ...[
                ChoiceChip(
                  label: Text(tab.label),
                  selected: selectedStatus == tab.code,
                  onSelected: (_) => onStatusChanged(tab.code),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              FilterChip(
                key: const Key('admin_catalog_low_stock_chip'),
                label: const Text('Stok Menipis'),
                selected: lowStockOnly,
                onSelected: (_) => onToggleLowStock(),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.borderSubtle),
      ],
    );
  }
}
