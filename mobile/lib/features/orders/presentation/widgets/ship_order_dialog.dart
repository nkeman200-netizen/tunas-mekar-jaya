import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';

class ShipOrderDialog extends StatefulWidget {
  const ShipOrderDialog({required this.orderCode, super.key});

  final String orderCode;

  static Future<String?> show(BuildContext context, {required String orderCode}) {
    return showDialog<String>(
      context: context,
      builder: (_) => ShipOrderDialog(orderCode: orderCode),
    );
  }

  @override
  State<ShipOrderDialog> createState() => _ShipOrderDialogState();
}

class _ShipOrderDialogState extends State<ShipOrderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: Text(
        'Kirim Pesanan & Input Resi',
        style: AppTypography.cardTitle,
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Masukkan nomor resi kurir untuk pesanan ${widget.orderCode}.',
              style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLength: 100,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Nomor Resi',
                hintText: 'Contoh: JP-99887766',
              ),
              validator: (value) =>
                  AdminOrderDetailCubit.validateTrackingNumber(value ?? ''),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: _submit,
          child: const Text('Simpan & Kirim'),
        ),
      ],
    );
  }
}
