import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';

class AdminCategoryDialogResult {
  const AdminCategoryDialogResult({
    required this.name,
    required this.description,
    required this.isActive,
  });

  final String name;
  final String? description;
  final bool isActive;
}

Future<AdminCategoryDialogResult?> showAdminCategoryDialog(
  BuildContext context, {
  AdminCategory? initial,
}) {
  return showDialog<AdminCategoryDialogResult>(
    context: context,
    builder: (ctx) => _AdminCategoryDialog(initial: initial),
  );
}

class _AdminCategoryDialog extends StatefulWidget {
  const _AdminCategoryDialog({this.initial});

  final AdminCategory? initial;

  @override
  State<_AdminCategoryDialog> createState() => _AdminCategoryDialogState();
}

class _AdminCategoryDialogState extends State<_AdminCategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial?.name ?? '');
    _descCtrl = TextEditingController(text: widget.initial?.description ?? '');
    _isActive = widget.initial?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(
      AdminCategoryDialogResult(
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Tambah Kategori' : 'Ubah Kategori'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('admin_category_name_input'),
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Kategori'),
                validator: (v) {
                  final trimmed = (v ?? '').trim();
                  if (trimmed.length < 2 || trimmed.length > 100) {
                    return 'Nama kategori harus 2–100 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('admin_category_desc_input'),
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (Opsional)',
                ),
                validator: (v) {
                  if ((v ?? '').trim().length > 500) {
                    return 'Deskripsi maksimal 500 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kategori Aktif'),
                value: _isActive,
                onChanged: (val) => setState(() => _isActive = val),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('admin_category_save_btn'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
