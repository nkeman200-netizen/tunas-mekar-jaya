import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_state.dart';

class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({
    required this.urlLauncherService,
    this.onBack,
    super.key,
  });

  final UrlLauncherService urlLauncherService;
  final VoidCallback? onBack;

  static const List<({String question, String answer})> _faqs = [
    (
      question: 'Bagaimana pengemasan tanaman hidup untuk pengiriman ekspedisi?',
      answer:
          'Tanaman bertanda khusus dikemas dengan penyangga batang, pelindung media lembap, dan kardus pelindung agar aman selama perjalanan.',
    ),
    (
      question: 'Bagaimana cara kerja metode Ambil di Toko?',
      answer:
          'Pilih Ambil di Toko saat Checkout agar ongkir dan biaya kemasan menjadi Rp0, selesaikan pembayaran, lalu ambil pesanan saat status Siap Diambil.',
    ),
    (
      question: 'Berapa lama batas waktu pembayaran pesanan?',
      answer:
          'Setiap pesanan memiliki batas pembayaran seragam 1 jam. Jika melewati batas waktu, sistem membatalkan otomatis dan mengembalikan stok.',
    ),
    (
      question: 'Bagaimana jika tanaman diterima dalam kondisi layu atau rusak?',
      answer:
          'Silakan hubungi kami langsung melalui tombol Chat WhatsApp Toko di bawah dengan menyertakan nomor pesanan dan foto kondisi tanaman.',
    ),
  ];

  Future<void> _copyWhatsapp(BuildContext context, String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nomor WhatsApp $number berhasil disalin.')),
    );
  }

  Future<void> _launchWhatsapp(
    BuildContext context, {
    required String url,
    required String number,
  }) async {
    final launched = await urlLauncherService.launchExternalUrl(url);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Aplikasi WhatsApp tidak tersedia. Gunakan Salin Nomor untuk menghubungi toko.',
          ),
          action: SnackBarAction(
            label: 'Salin Nomor',
            onPressed: () => _copyWhatsapp(context, number),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Pusat Bantuan'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          children: [
            BlocBuilder<HelpCubit, HelpState>(
              builder: (context, state) => _buildWhatsappCard(context, state),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text('Pertanyaan Umum (FAQ)', style: AppTypography.sectionHeader),
            const SizedBox(height: AppSpacing.smMd),
            for (final faq in _faqs) ...[
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(faq.question, style: AppTypography.body.copyWith(fontWeight: FontWeight.w500)),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        faq.answer,
                        style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWhatsappCard(BuildContext context, HelpState state) {
    switch (state) {
      case HelpInitial():
      case HelpLoading():
        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceBotanicalTint,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: const Center(child: CircularProgressIndicator()),
        );
      case HelpFailure(:final failure):
        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceWarmPaper,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kontak WhatsApp Toko', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                failure.message,
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
              ),
              const SizedBox(height: AppSpacing.smMd),
              OutlinedButton(
                onPressed: () => context.read<HelpCubit>().loadStoreHelp(),
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        );
      case HelpLoaded(:final info):
        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceBotanicalTint,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(info.storeName, style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(info.storeAddress, style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              Text(
                info.whatsappNumber,
                style: AppTypography.tabularMeta.copyWith(color: AppColors.stateSuccess),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('help_whatsapp_launch_btn'),
                  onPressed: () => _launchWhatsapp(
                    context,
                    url: info.whatsappUrl,
                    number: info.whatsappNumber,
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('Chat WhatsApp Toko'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('help_whatsapp_copy_btn'),
                  onPressed: () => _copyWhatsapp(context, info.whatsappNumber),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Salin Nomor WhatsApp'),
                ),
              ),
            ],
          ),
        );
    }
  }
}
