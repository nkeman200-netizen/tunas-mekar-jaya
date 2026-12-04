import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

/// Konfigurasi ThemeData resmi terkunci Light Mode (DESIGN.md).
class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: AppColors.brandPrimary,
      onPrimary: AppColors.canvasBg,
      secondary: AppColors.brandSecondary,
      onSecondary: AppColors.canvasBg,
      surface: AppColors.surfaceCard,
      onSurface: AppColors.inkPrimary,
      error: AppColors.stateDanger,
      onError: AppColors.canvasBg,
      outline: AppColors.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.canvasBg,
      fontFamily: AppTypography.bodyFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvasBg,
        foregroundColor: AppColors.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: AppTypography.pageHeading,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandPrimary,
          foregroundColor: AppColors.canvasBg,
          disabledBackgroundColor: AppColors.borderSubtle,
          disabledForegroundColor: AppColors.inkSecondary,
          minimumSize: const Size.fromHeight(AppSpacing.minTapTarget),
          textStyle: AppTypography.cta,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
          ),
        ).copyWith(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(
                color: AppColors.brandSecondary,
                width: 2,
              );
            }
            return BorderSide.none;
          }),
        ),
      ),
    );
  }
}
