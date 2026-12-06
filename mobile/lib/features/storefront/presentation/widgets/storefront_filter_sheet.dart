import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

class StorefrontFilterResult {
  const StorefrontFilterResult({
    this.categoryId,
    this.growingMedium,
    this.minPrice,
    this.maxPrice,
  });

  final int? categoryId;
  final String? growingMedium;
  final int? minPrice;
  final int? maxPrice;
}

Future<StorefrontFilterResult?> showStorefrontFilterSheet(
  BuildContext context, {
  required List<StorefrontCategory> categories,
  required List<String> growingMediumOptions,
  required StorefrontFilterQuery current,
}) {
  return showModalBottomSheet<StorefrontFilterResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => _StorefrontFilterSheet(
      categories: categories,
      growingMediumOptions: growingMediumOptions,
      current: current,
    ),
  );
}

class _StorefrontFilterSheet extends StatefulWidget {
  const _StorefrontFilterSheet({
    required this.categories,
    required this.growingMediumOptions,
    required this.current,
  });

  final List<StorefrontCategory> categories;
  final List<String> growingMediumOptions;
  final StorefrontFilterQuery current;

  @override
  State<_StorefrontFilterSheet> createState() => _StorefrontFilterSheetState();
}

class _StorefrontFilterSheetState extends State<_StorefrontFilterSheet> {
  int? _categoryId;
  String? _growingMedium;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  String? _priceError;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.current.categoryId;
    _growingMedium = widget.current.growingMedium;
    _minCtrl = TextEditingController(
      text: widget.current.minPrice?.toString() ?? '',
    );
    _maxCtrl = TextEditingController(
      text: widget.current.maxPrice?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    final minVal = _minCtrl.text.trim().isEmpty
        ? null
        : int.tryParse(_minCtrl.text.trim());
    final maxVal = _maxCtrl.text.trim().isEmpty
        ? null
        : int.tryParse(_maxCtrl.text.trim());
    if ((_minCtrl.text.trim().isNotEmpty && (minVal == null || minVal < 0)) ||
        (_maxCtrl.text.trim().isNotEmpty && (maxVal == null || maxVal < 0))) {
      setState(() => _priceError = 'Masukkan nominal harga bulat non-negatif.');
      return;
    }
    if (minVal != null && maxVal != null && minVal > maxVal) {
      setState(
        () => _priceError = 'Harga minimum tidak boleh melebihi maksimum.',
      );
      return;
    }

    Navigator.of(context).pop(
      StorefrontFilterResult(
        categoryId: _categoryId,
        growingMedium: _growingMedium,
        minPrice: minVal,
        maxPrice: maxVal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.md,
          AppSpacing.screenMargin,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Filter Produk', style: AppTypography.sectionHeader),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _categoryId = null;
                      _growingMedium = null;
                      _minCtrl.clear();
                      _maxCtrl.clear();
                      _priceError = null;
                    }),
                    child: const Text('Reset'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (widget.categories.isNotEmpty) ...[
                const Text('Kategori', style: AppTypography.cardTitle),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final cat in widget.categories)
                      ChoiceChip(
                        label: Text(cat.name),
                        selected: _categoryId == cat.id,
                        onSelected: (sel) =>
                            setState(() => _categoryId = sel ? cat.id : null),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (widget.growingMediumOptions.isNotEmpty) ...[
                const Text('Media Tanam', style: AppTypography.cardTitle),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final med in widget.growingMediumOptions)
                      ChoiceChip(
                        label: Text(med),
                        selected: _growingMedium == med,
                        onSelected: (sel) =>
                            setState(() => _growingMedium = sel ? med : null),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              const Text('Rentang Harga (Rp)', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Minimum'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: _maxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Maksimum'),
                    ),
                  ),
                ],
              ),
              if (_priceError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _priceError!,
                  style: AppTypography.caption.copyWith(color: AppColors.stateDanger),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('storefront_filter_apply_btn'),
                  onPressed: _apply,
                  child: const Text('Terapkan Filter'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
