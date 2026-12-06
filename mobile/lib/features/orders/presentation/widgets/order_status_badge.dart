import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

class OrderVisualStatus {
  const OrderVisualStatus({
    required this.label,
    required this.foreground,
    required this.background,
    required this.borderColor,
  });

  final String label;
  final Color foreground;
  final Color background;
  final Color borderColor;
}

class OrderStatusHelper {
  const OrderStatusHelper._();

  static OrderVisualStatus resolve(String status) {
    switch (status) {
      case 'pending_payment':
        return const OrderVisualStatus(
          label: 'Belum Bayar',
          foreground: AppColors.stateWarning,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.stateWarning,
        );
      case 'processing':
        return const OrderVisualStatus(
          label: 'Diproses',
          foreground: AppColors.brandSecondary,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.brandSecondary,
        );
      case 'shipped':
        return const OrderVisualStatus(
          label: 'Dikirim',
          foreground: AppColors.brandSecondary,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.brandSecondary,
        );
      case 'ready_for_pickup':
        return const OrderVisualStatus(
          label: 'Siap Diambil',
          foreground: AppColors.stateSuccess,
          background: AppColors.surfaceBotanicalTint,
          borderColor: AppColors.stateSuccess,
        );
      case 'completed':
        return const OrderVisualStatus(
          label: 'Selesai',
          foreground: AppColors.stateSuccess,
          background: AppColors.surfaceBotanicalTint,
          borderColor: AppColors.stateSuccess,
        );
      case 'cancel_requested':
        return const OrderVisualStatus(
          label: 'Ajuan Batal',
          foreground: AppColors.stateWarning,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.stateWarning,
        );
      case 'cancelled':
        return const OrderVisualStatus(
          label: 'Dibatalkan',
          foreground: AppColors.stateDanger,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.stateDanger,
        );
      default:
        return const OrderVisualStatus(
          label: 'Diproses',
          foreground: AppColors.inkSecondary,
          background: AppColors.surfaceWarmPaper,
          borderColor: AppColors.borderSubtle,
        );
    }
  }

  static String fulfillmentLabel(String method) {
    return method == 'pickup' ? 'Ambil di Toko' : 'Ekspedisi';
  }

  static String? refundLabel(String? refundStatus) {
    switch (refundStatus) {
      case 'pending':
        return 'Menunggu Refund';
      case 'completed':
        return 'Refund Selesai';
      default:
        return null;
    }
  }

  static String formatShortDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) {
      return '-';
    }
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) {
      return iso;
    }
    final local = parsed.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agt',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]} ${local.year}, $hh:$mm';
  }
}

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({required this.status, super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final visual = OrderStatusHelper.resolve(status);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: visual.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
        border: Border.all(color: visual.borderColor),
      ),
      child: Text(
        visual.label,
        style: AppTypography.caption.copyWith(
          color: visual.foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
