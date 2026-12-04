import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';

/// Single Source of Truth tipografi (Inter untuk Heading/Harga + Roboto untuk Body).
class AppTypography {
  const AppTypography._();

  static const String headingFamily = 'Inter';
  static const String bodyFamily = 'Roboto';

  static const TextStyle pageHeading = TextStyle(
    fontFamily: headingFamily,
    fontSize: 20,
    height: 24 / 20,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w600,
    color: AppColors.inkPrimary,
  );

  static const TextStyle sectionHeader = TextStyle(
    fontFamily: headingFamily,
    fontSize: 18,
    height: 24 / 18,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w500,
    color: AppColors.inkPrimary,
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: headingFamily,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    color: AppColors.inkPrimary,
  );

  static const TextStyle cta = TextStyle(
    fontFamily: headingFamily,
    fontSize: 16,
    height: 22 / 16,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle price = TextStyle(
    fontFamily: headingFamily,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w700,
    color: AppColors.inkPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle tabularMeta = TextStyle(
    fontFamily: headingFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: AppColors.inkPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    color: AppColors.inkPrimary,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 12,
    height: 16.8 / 12,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w400,
    color: AppColors.inkSecondary,
  );
}
