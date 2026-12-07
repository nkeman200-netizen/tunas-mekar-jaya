import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

List<OrderSummary> mergeUniqueOrders(
  List<OrderSummary> existing,
  List<OrderSummary> incoming,
) {
  final seen = existing.map((e) => e.id).toSet();
  final out = List<OrderSummary>.from(existing);
  for (final item in incoming) {
    if (seen.add(item.id)) {
      out.add(item);
    }
  }
  return out;
}

Future<bool> showConfirmOrderReceivedDialog(
  BuildContext context, {
  required String orderCode,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: const Text('Konfirmasi Pesanan Diterima'),
      content: Text(
        'Pastikan seluruh tanaman/produk pada pesanan $orderCode sudah diterima dalam kondisi baik.',
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Ya, Sudah Diterima'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

String normalizeCancellationReason(String raw) {
  return raw
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

Future<bool> showInstantCancelDialog(
  BuildContext context, {
  required String orderCode,
}) async {
  return showOwnerDecisionDialog(
    context,
    title: 'Batalkan Pesanan?',
    message:
        'Pesanan $orderCode akan langsung dibatalkan dan stok tanaman dikembalikan ke toko.',
    confirmLabel: 'Ya, Batalkan',
    cancelLabel: 'Kembali',
    isDanger: true,
  );
}

Future<String?> showRequestCancelDialog(
  BuildContext context, {
  required String orderCode,
}) async {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _RequestCancelDialog(orderCode: orderCode),
  );
}

Future<({bool proceed, String? reason})> promptCustomerCancellationReason(
  BuildContext context, {
  required OrderSummary order,
}) async {
  if (order.status == 'pending_payment') {
    final confirmed = await showInstantCancelDialog(
      context,
      orderCode: order.orderCode,
    );
    return (proceed: confirmed, reason: null);
  }
  if (order.status == 'processing' && order.paymentStatus == 'paid') {
    final reason = await showRequestCancelDialog(
      context,
      orderCode: order.orderCode,
    );
    return (proceed: reason != null, reason: reason);
  }
  return (proceed: false, reason: null);
}

Future<bool> showOwnerDecisionDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
  bool isDanger = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isDanger ? AppColors.stateDanger : null,
            minimumSize: const Size(88, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class _RequestCancelDialog extends StatefulWidget {
  const _RequestCancelDialog({required this.orderCode});

  final String orderCode;

  @override
  State<_RequestCancelDialog> createState() => _RequestCancelDialogState();
}

class _RequestCancelDialogState extends State<_RequestCancelDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: const Text('Ajukan Pembatalan'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pesanan ${widget.orderCode} sudah dibayar dan sedang diproses. Pengajuan akan ditinjau oleh Owner Toko.',
            ),
            const SizedBox(height: AppSpacing.smMd),
            TextFormField(
              controller: _controller,
              maxLines: 3,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'Alasan Pembatalan',
                hintText: 'Contoh: Ingin ubah alamat pengiriman',
              ),
              validator: (value) {
                final clean = normalizeCancellationReason(value ?? '');
                final len = clean.runes.length;
                if (len < 5) {
                  return 'Alasan pembatalan wajib diisi minimal 5 karakter.';
                }
                if (len > 255) {
                  return 'Alasan pembatalan maksimal 255 karakter.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() == true) {
              Navigator.of(context).pop(
                normalizeCancellationReason(_controller.text),
              );
            }
          },
          child: const Text('Kirim Pengajuan'),
        ),
      ],
    );
  }
}
