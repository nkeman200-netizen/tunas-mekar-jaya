import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_explore_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_filter_sheet.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

class StorefrontExplorePage extends StatefulWidget {
  const StorefrontExplorePage({
    required this.onOpenProduct,
    this.onBack,
    super.key,
  });

  final ValueChanged<StorefrontProduct> onOpenProduct;
  final VoidCallback? onBack;

  @override
  State<StorefrontExplorePage> createState() => _StorefrontExplorePageState();
}

class _StorefrontExplorePageState extends State<StorefrontExplorePage> {
  final _searchCtrl = TextEditingController();

  static const List<({String code, String label})> _sortOptions = [
    (code: 'latest', label: 'Terbaru'),
    (code: 'popular', label: 'Terlaris'),
    (code: 'price_asc', label: 'Termurah'),
    (code: 'price_desc', label: 'Termahal'),
  ];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = context.read<StorefrontExploreCubit>().state.query.search;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    StorefrontExploreState state,
  ) async {
    final res = await showStorefrontFilterSheet(
      context,
      categories: state.categories,
      growingMediumOptions: state.growingMediumOptions,
      current: state.query,
    );
    if (res != null && context.mounted) {
      await context.read<StorefrontExploreCubit>().applyFilters(
            categoryId: res.categoryId,
            growingMedium: res.growingMedium,
            minPrice: res.minPrice,
            maxPrice: res.maxPrice,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StorefrontExploreCubit, StorefrontExploreState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Eksplorasi Katalog'),
            actions: [
              IconButton(
                key: const Key('explore_filter_btn'),
                tooltip: 'Filter Lanjutan',
                onPressed: () => _openFilterSheet(context, state),
                icon: Icon(
                  Icons.tune,
                  color: state.query.hasActiveFilters
                      ? AppColors.brandSecondary
                      : AppColors.inkPrimary,
                ),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.smMd,
                  AppSpacing.screenMargin,
                  AppSpacing.xs,
                ),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchCtrl,
                  builder: (context, value, _) => TextField(
                    key: const Key('explore_search_input'),
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) =>
                        context.read<StorefrontExploreCubit>().search(v),
                    decoration: InputDecoration(
                      hintText: 'Cari tanaman, media tanam, atau pupuk...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: value.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _searchCtrl.clear();
                                context.read<StorefrontExploreCubit>().search('');
                              },
                              icon: const Icon(Icons.close),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              if (state.recentSearches.isNotEmpty ||
                  state.popularKeywords.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenMargin,
                    ),
                    children: [
                      for (final kw in [
                        ...state.recentSearches,
                        ...state.popularKeywords.where(
                          (k) => !state.recentSearches.contains(k),
                        ),
                      ].take(6)) ...[
                        ActionChip(
                          label: Text(kw),
                          onPressed: () {
                            _searchCtrl.text = kw;
                            context.read<StorefrontExploreCubit>().search(kw);
                          },
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                    ],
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
                    for (final opt in _sortOptions) ...[
                      ChoiceChip(
                        label: Text(opt.label),
                        selected: state.query.sort == opt.code,
                        onSelected: (_) =>
                            context.read<StorefrontExploreCubit>().setSort(opt.code),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              Expanded(child: _buildBody(context, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, StorefrontExploreState state) {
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
              OutlinedButton(onPressed: () => context.read<StorefrontExploreCubit>().initialize(), child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }
    if (state.products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.eco_outlined, size: 40, color: AppColors.inkSecondary),
              const SizedBox(height: AppSpacing.md),
              const Text('Produk Tidak Ditemukan', style: AppTypography.sectionHeader),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () {
                  _searchCtrl.clear();
                  context.read<StorefrontExploreCubit>().resetAll();
                },
                child: const Text('Reset Pencarian & Filter'),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      itemCount: state.products.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.smMd,
        mainAxisSpacing: AppSpacing.smMd,
        childAspectRatio: 0.76,
      ),
      itemBuilder: (context, index) => StorefrontProductCard(
        product: state.products[index],
        onTap: () => widget.onOpenProduct(state.products[index]),
      ),
    );
  }
}
