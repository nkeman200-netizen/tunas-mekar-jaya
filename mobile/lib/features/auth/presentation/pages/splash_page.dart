import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

/// Layar Splash otomatis (DEC-9 & Opsi B: tanpa tombol Mulai & tanpa layar penahan offline).
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  static const String logoAssetPath = 'assets/images/logo_tunas_mekar_jaya.png';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvasBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  logoAssetPath,
                  width: 120,
                  height: 172,
                  fit: BoxFit.contain,
                  semanticLabel: 'Logo Tunas Mekar Jaya',
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Tunas Mekar Jaya',
                  style: AppTypography.pageHeading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya',
                  style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.stateSuccess,
                  ),
                ),
                const SizedBox(height: AppSpacing.smMd),
                const Text(
                  'Memeriksa sesi akun...',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
