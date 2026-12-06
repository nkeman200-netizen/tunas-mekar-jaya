import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';

class AdminStaffFilterBar extends StatelessWidget {
  const AdminStaffFilterBar({
    required this.searchController,
    required this.statusFilter,
    required this.onSearchSubmitted,
    required this.onClearSearch,
    required this.onStatusChanged,
    super.key,
  });

  final TextEditingController searchController;
  final String statusFilter;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onStatusChanged;

  static const List<({String code, String label})> _tabs = [
    (code: 'all', label: 'Semua'),
    (code: 'active', label: 'Aktif'),
    (code: 'inactive', label: 'Nonaktif'),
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
            builder: (context, value, _) => TextField(
              controller: searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: onSearchSubmitted,
              decoration: InputDecoration(
                hintText: 'Cari nama, email, atau no. HP...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: value.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: onClearSearch,
                        icon: const Icon(Icons.close),
                      )
                    : null,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin),
            children: [
              for (final tab in _tabs) ...[
                ChoiceChip(
                  label: Text(tab.label),
                  selected: statusFilter == tab.code,
                  onSelected: (_) => onStatusChanged(tab.code),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.borderSubtle),
      ],
    );
  }
}
