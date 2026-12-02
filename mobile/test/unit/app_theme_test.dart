import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

void main() {
  group('AppTheme & Design Tokens (Clean Botanical Modern)', () {
    test('locks ThemeMode.light with official canvas and brand tokens', () {
      final theme = AppTheme.light;

      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppColors.canvasBg);
      expect(AppColors.canvasBg, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.primary, AppColors.brandPrimary);
      expect(AppColors.brandPrimary, const Color(0xFF000000));
      expect(theme.colorScheme.secondary, AppColors.brandSecondary);
      expect(AppColors.brandSecondary, const Color(0xFF19499F));
      expect(AppColors.stateSuccess, const Color(0xFF067647));
      expect(AppColors.stateDanger, const Color(0xFFB42318));
    });

    test('uses Inter for headings/price with tabularFigures and Roboto for body', () {
      expect(AppTypography.pageHeading.fontFamily, 'Inter');
      expect(AppTypography.body.fontFamily, 'Roboto');
      expect(AppTypography.price.fontFamily, 'Inter');
      expect(
        AppTypography.price.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('exposes 8-point grid spacing and button height constants', () {
      expect(AppSpacing.screenMargin, 16.0);
      expect(AppSpacing.radiusButton, 8.0);
      expect(AppSpacing.radiusCard, 12.0);
      expect(AppSpacing.minTapTarget, greaterThanOrEqualTo(44.0));
    });
  });
}
