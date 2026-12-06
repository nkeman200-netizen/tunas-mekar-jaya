import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

/// Konten etalase & placeholder bersih siap sambung untuk Epik 1.3 & Epik 2.
class ShellPlaceholderView extends StatelessWidget {
  const ShellPlaceholderView({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: AppColors.stateSuccess),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: AppTypography.sectionHeader,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle,
                style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: onAction,
                    child: Text(actionLabel!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pratinjau Beranda bersih (selaras Penpot v2 07a/08a, Zero AI-Slop).
class HomeCatalogPreviewBody extends StatelessWidget {
  const HomeCatalogPreviewBody({
    this.greetingName,
    super.key,
  });

  final String? greetingName;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        if (greetingName != null && greetingName!.trim().isNotEmpty) ...[
          Text(
            'Halo, $greetingName',
            style: AppTypography.cardTitle.copyWith(color: AppColors.stateSuccess),
          ),
          const SizedBox(height: AppSpacing.smMd),
        ],
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceWarmPaper,
            borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, size: 18, color: AppColors.inkSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Cari tanaman hias, pot, atau media tanam...',
                  style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text('Katalog Pilihan', style: AppTypography.sectionHeader),
        const SizedBox(height: AppSpacing.smMd),
        const Row(
          children: [
            Expanded(
              child: _PreviewPlantCard(
                title: 'Monstera Deliciosa',
                meta: 'Pot 20 cm • Media sekam',
                price: 'Rp 145.000',
              ),
            ),
            SizedBox(width: AppSpacing.smMd),
            Expanded(
              child: _PreviewPlantCard(
                title: 'Pot Terakota Polos',
                meta: 'Diameter 20 cm • Stok 12',
                price: 'Rp 35.000',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PreviewPlantCard extends StatelessWidget {
  const _PreviewPlantCard({
    required this.title,
    required this.meta,
    required this.price,
  });

  final String title;
  final String meta;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 104,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surfaceBotanicalTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
            ),
            child: const Icon(
              Icons.eco_outlined,
              size: 28,
              color: AppColors.stateSuccess,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: AppTypography.cardTitle.copyWith(fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            meta,
            style: AppTypography.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(price, style: AppTypography.price),
        ],
      ),
    );
  }
}
