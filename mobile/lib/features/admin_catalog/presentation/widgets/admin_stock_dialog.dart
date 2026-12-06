import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';

Future<int?> showAdminStockDialog(
  BuildContext context, {
  required String productName,
  required int currentStock,
}) {
  return showDialog<int>(
    context: context,
    builder: (ctx) => _AdminStockDialog(
      productName: productName,
      currentStock: currentStock,
    ),
  );
}

class _AdminStockDialog extends StatefulWidget {
  const _AdminStockDialog({
    required this.productName,
    required this.currentStock,
  });

  final String productName;
  final int currentStock;

  @override
  State<_AdminStockDialog> createState() => _AdminStockDialogState();
}

class _AdminStockDialogState extends State<_AdminStockDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentStock.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final parsed = int.parse(_controller.text.trim());
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Atur Stok Produk'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.productName, style: AppTypography.body),
            const SizedBox(height: AppSpacing.smMd),
            TextFormField(
              key: const Key('admin_stock_dialog_input'),
              controller: _controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah Stok Baru'),
              validator: (val) {
                final parsed = int.tryParse((val ?? '').trim());
                if (parsed == null || parsed < 0 || parsed > 1000000) {
                  return 'Stok harus berupa angka 0–1.000.000.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('admin_stock_dialog_save'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
