import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';

class AdminStaffCard extends StatelessWidget {
  const AdminStaffCard({
    required this.staff,
    required this.isMutating,
    required this.actionsLocked,
    required this.onEdit,
    required this.onToggleStatus,
    super.key,
  });

  final AdminStaffUser staff;
  final bool isMutating;
  final bool actionsLocked;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final statusColor =
        staff.isActive ? AppColors.stateSuccess : AppColors.inkSecondary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(staff.name, style: AppTypography.cardTitle),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  staff.isActive ? 'Aktif' : 'Nonaktif',
                  style: AppTypography.caption.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(staff.email, style: AppTypography.body),
          if (staff.phone != null && staff.phone!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              staff.phone!,
              style: AppTypography.tabularMeta.copyWith(
                fontSize: 12,
                color: AppColors.inkSecondary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton(
                onPressed: actionsLocked ? null : onEdit,
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Ubah'),
              ),
              TextButton(
                onPressed: actionsLocked ? null : onToggleStatus,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: staff.isActive
                      ? AppColors.stateDanger
                      : AppColors.stateSuccess,
                ),
                child: isMutating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(staff.isActive ? 'Nonaktifkan' : 'Aktifkan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
