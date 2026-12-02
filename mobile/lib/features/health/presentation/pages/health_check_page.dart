import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_state.dart';

/// Layar diagnostik Walking Skeleton untuk memverifikasi konektivitas API & token DESIGN.md.
class HealthCheckPage extends StatelessWidget {
  const HealthCheckPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tunas Mekar Jaya'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: BlocBuilder<HealthCheckCubit, HealthCheckState>(
            builder: (context, state) {
              final isLoading = state is HealthCheckLoading;
              final buttonLabel = switch (state) {
                HealthCheckInitial() => 'Periksa Koneksi',
                HealthCheckLoading() => 'Memeriksa Koneksi...',
                HealthCheckSuccess() => 'Periksa Koneksi Ulang',
                HealthCheckFailure() => 'Coba Lagi',
              };

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Status Layanan API',
                    style: AppTypography.sectionHeader,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: _buildStatusBody(state),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () => context.read<HealthCheckCubit>().checkHealth(),
                    child: Text(buttonLabel),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBody(HealthCheckState state) {
    return switch (state) {
      HealthCheckInitial() => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Belum Diperiksa', style: AppTypography.cardTitle),
            SizedBox(height: AppSpacing.sm),
            Text(
              'Belum memeriksa koneksi server. Tekan tombol di bawah untuk menguji koneksi ke REST API.',
              style: AppTypography.body,
            ),
          ],
        ),
      HealthCheckLoading() => const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.brandPrimary,
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Menghubungi server Tunas Mekar Jaya...',
                style: AppTypography.body,
              ),
            ),
          ],
        ),
      HealthCheckSuccess(:final status) => _SuccessStatusCard(status: status),
      HealthCheckFailure(:final failure) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Gagal Terhubung',
              style: AppTypography.cardTitle.copyWith(
                color: AppColors.stateDanger,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(failure.message, style: AppTypography.body),
          ],
        ),
    };
  }
}

class _SuccessStatusCard extends StatelessWidget {
  const _SuccessStatusCard({required this.status});

  final HealthStatus status;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Terhubung',
          style: AppTypography.cardTitle.copyWith(
            color: AppColors.stateSuccess,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _MetadataRow(label: 'Layanan', value: status.service),
        const SizedBox(height: AppSpacing.sm),
        _MetadataRow(label: 'Versi Kontrak', value: status.version),
        const SizedBox(height: AppSpacing.sm),
        _MetadataRow(label: 'Waktu Server', value: status.timestamp),
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(label, style: AppTypography.caption),
        ),
        Expanded(
          child: Text(value, style: AppTypography.tabularMeta),
        ),
      ],
    );
  }
}
