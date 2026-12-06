import 'package:flutter/material.dart';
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
