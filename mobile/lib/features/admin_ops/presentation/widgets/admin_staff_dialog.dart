import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';

class AdminStaffDialogResult {
  const AdminStaffDialogResult({
    required this.name,
    required this.email,
    required this.phone,
    required this.password,
    required this.isActive,
  });

  final String name;
  final String email;
  final String? phone;
  final String? password;
  final bool isActive;
}

Future<AdminStaffDialogResult?> showAdminStaffDialog(
  BuildContext context, {
  AdminStaffUser? initial,
}) {
  return showDialog<AdminStaffDialogResult>(
    context: context,
    builder: (ctx) => _AdminStaffDialog(initial: initial),
  );
}

class _AdminStaffDialog extends StatefulWidget {
  const _AdminStaffDialog({this.initial});

  final AdminStaffUser? initial;

  @override
  State<_AdminStaffDialog> createState() => _AdminStaffDialogState();
}

class _AdminStaffDialogState extends State<_AdminStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  final _passwordCtrl = TextEditingController();
  late bool _isActive;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial?.name ?? '');
    _emailCtrl = TextEditingController(text: widget.initial?.email ?? '');
    _phoneCtrl = TextEditingController(text: widget.initial?.phone ?? '');
    _isActive = widget.initial?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final phone = _phoneCtrl.text.trim();
    final pass = _passwordCtrl.text;
    Navigator.of(context).pop(
      AdminStaffDialogResult(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: phone.isEmpty ? null : phone,
        password: pass.isEmpty ? null : pass,
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Ubah Akun Karyawan' : 'Tambah Karyawan Baru'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('admin_staff_name_input'),
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                validator: (v) {
                  final len = (v ?? '').trim().length;
                  if (len < 2 || len > 120) {
                    return 'Nama harus 2–120 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('admin_staff_email_input'),
                controller: _emailCtrl,
                enabled: !_isEdit,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Login'),
                validator: (v) {
                  final email = (v ?? '').trim();
                  if (email.isEmpty || !email.contains('@')) {
                    return 'Format email tidak valid.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('admin_staff_phone_input'),
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'No. HP (Opsional)'),
                validator: (v) {
                  final trimmed = (v ?? '').trim();
                  if (trimmed.isNotEmpty && (trimmed.length < 8 || trimmed.length > 20)) {
                    return 'No. HP harus 8–20 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('admin_staff_password_input'),
                controller: _passwordCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: _isEdit ? 'Kata Sandi Baru (Opsional)' : 'Kata Sandi Awal',
                ),
                validator: (v) {
                  final pass = v ?? '';
                  if (!_isEdit && (pass.length < 8 || pass.length > 72)) {
                    return 'Kata sandi wajib 8–72 karakter.';
                  }
                  if (_isEdit && pass.isNotEmpty && (pass.length < 8 || pass.length > 72)) {
                    return 'Kata sandi baru wajib 8–72 karakter.';
                  }
                  return null;
                },
              ),
              if (_isEdit) ...[
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Akun Aktif'),
                  value: _isActive,
                  onChanged: (val) => setState(() => _isActive = val),
                ),
              ],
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
          key: const Key('admin_staff_save_btn'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
