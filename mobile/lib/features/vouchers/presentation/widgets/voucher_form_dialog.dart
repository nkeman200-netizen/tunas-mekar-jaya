import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

class VoucherFormDialog extends StatefulWidget {
  const VoucherFormDialog({
    required this.onSubmit,
    this.initial,
    super.key,
  });

  final OwnerVoucher? initial;
  final Future<AppFailure?> Function(VoucherUpsertInput input) onSubmit;

  @override
  State<VoucherFormDialog> createState() => _VoucherFormDialogState();
}

class _VoucherFormDialogState extends State<VoucherFormDialog> {
  static final RegExp _codeRegex = RegExp(r'^[A-Z0-9_-]{3,40}$');
  static const int _maxAmountIdr = 1000000000;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _valueController;
  late final TextEditingController _maxDiscountController;
  late final TextEditingController _minPurchaseController;
  late final TextEditingController _quotaController;

  late VoucherDiscountType _discountType;
  late DateTime _startsAt;
  late DateTime _expiresAt;
  late bool _isActive;

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEdit => widget.initial != null;
  bool get _isCodeLocked => (widget.initial?.usedCount ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    final v = widget.initial;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day, 0, 0);
    final nextWeekEnd =
        todayStart.add(const Duration(days: 7, hours: 23, minutes: 59));

    _codeController = TextEditingController(text: v?.code ?? '');
    _nameController = TextEditingController(text: v?.name ?? '');
    _descriptionController = TextEditingController(text: v?.description ?? '');
    _valueController = TextEditingController(
      text: v != null ? v.discountValue.toString() : '',
    );
    _maxDiscountController = TextEditingController(
      text: v?.maxDiscountAmount != null ? v!.maxDiscountAmount.toString() : '',
    );
    _minPurchaseController = TextEditingController(
      text: v != null ? v.minPurchase.toString() : '0',
    );
    _quotaController = TextEditingController(
      text: v != null ? v.quota.toString() : '',
    );

    _discountType = v?.discountType ?? VoucherDiscountType.fixed;
    _startsAt = v != null ? v.startsAt.toLocal() : todayStart;
    _expiresAt = v != null ? v.expiresAt.toLocal() : nextWeekEnd;
    _isActive = v?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _valueController.dispose();
    _maxDiscountController.dispose();
    _minPurchaseController.dispose();
    _quotaController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _startsAt : _expiresAt;
    final baseFirst = DateTime(2024, 1, 1);
    final firstDate = current.isBefore(baseFirst) ? current : baseFirst;
    final lastDate = DateTime(2035, 12, 31);

    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _errorMessage = null;
      if (isStart) {
        _startsAt = DateTime(picked.year, picked.month, picked.day, 0, 0);
      } else {
        _expiresAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      }
    });
  }

  String _formatDateLabel(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $h:$min';
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (!_expiresAt.isAfter(_startsAt)) {
      setState(() {
        _errorMessage = 'Tanggal berakhir harus lebih akhir dari tanggal mulai.';
      });
      return;
    }

    final code = _codeController.text.trim().toUpperCase();
    final name = _nameController.text.trim();
    final desc = _descriptionController.text.trim();
    final value = int.parse(_valueController.text.trim());
    final maxDiscount = _discountType == VoucherDiscountType.percentage &&
            _maxDiscountController.text.trim().isNotEmpty
        ? int.parse(_maxDiscountController.text.trim())
        : null;
    final minPurchase = int.parse(_minPurchaseController.text.trim());
    final quota = int.parse(_quotaController.text.trim());

    final input = VoucherUpsertInput(
      code: code,
      name: name,
      description: desc.isEmpty ? null : desc,
      discountType: _discountType,
      discountValue: value,
      maxDiscountAmount: maxDiscount,
      minPurchase: minPurchase,
      quota: quota,
      startsAt: _startsAt.toUtc(),
      expiresAt: _expiresAt.toUtc(),
      isActive: _isActive,
    );

    setState(() => _isSubmitting = true);
    final failure = await widget.onSubmit(input);
    if (!mounted) {
      return;
    }
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }

    String msg = failure.message;
    if (failure is ValidationFailure && failure.fieldErrors.isNotEmpty) {
      msg = failure.fieldErrors.values.first;
    }
    setState(() {
      _isSubmitting = false;
      _errorMessage = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final minQuota = math.max(1, widget.initial?.usedCount ?? 0);

    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
      ),
      title: Text(_isEdit ? 'Ubah Voucher' : 'Tambah Voucher'),
      content: SizedBox(
        width: 340,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.smMd),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                    border: Border.all(color: AppColors.stateDanger),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.stateDanger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.smMd),
              ],
              TextFormField(
                key: const Key('voucher_form_code_field'),
                controller: _codeController,
                enabled: !_isCodeLocked && !_isSubmitting,
                textCapitalization: TextCapitalization.characters,
                maxLength: 40,
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Kode Voucher',
                  hintText: 'Contoh: PANEN20K',
                  helperText: _isCodeLocked
                      ? 'Kode dikunci karena sudah dipakai ${widget.initial!.usedCount}x.'
                      : 'Huruf kapital, angka, _ atau - (3-40 karakter)',
                  helperMaxLines: 2,
                ),
                validator: (raw) {
                  final normalized = (raw ?? '').trim().toUpperCase();
                  if (!_codeRegex.hasMatch(normalized)) {
                    return 'Kode harus 3-40 karakter (A-Z, 0-9, _, -) tanpa spasi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('voucher_form_name_field'),
                controller: _nameController,
                enabled: !_isSubmitting,
                maxLength: 120,
                decoration: const InputDecoration(
                  counterText: '',
                  labelText: 'Nama Promo',
                  hintText: 'Contoh: Diskon Akhir Tahun',
                ),
                validator: (raw) {
                  final trimmed = (raw ?? '').trim();
                  if (trimmed.length < 3) {
                    return 'Nama voucher minimal 3 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('voucher_form_description_field'),
                controller: _descriptionController,
                enabled: !_isSubmitting,
                maxLines: 2,
                maxLength: 255,
                decoration: const InputDecoration(
                  counterText: '',
                  labelText: 'Deskripsi (Opsional)',
                ),
              ),
              const SizedBox(height: AppSpacing.smMd),
              Text('Tipe Diskon', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final type in VoucherDiscountType.values)
                    ChoiceChip(
                      key: Key('voucher_form_type_${type.apiValue}'),
                      label: Text(type.label),
                      selected: _discountType == type,
                      onSelected: _isSubmitting
                          ? null
                          : (_) {
                              setState(() {
                                _discountType = type;
                                if (type == VoucherDiscountType.fixed) {
                                  _maxDiscountController.clear();
                                }
                              });
                            },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('voucher_form_value_field'),
                controller: _valueController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _discountType == VoucherDiscountType.fixed
                      ? 'Nominal Diskon (Rp)'
                      : 'Persentase Diskon (%)',
                  hintText: _discountType == VoucherDiscountType.fixed
                      ? 'Minimal 1000'
                      : '1 - 100',
                ),
                validator: (raw) {
                  final val = int.tryParse((raw ?? '').trim());
                  if (val == null) {
                    return 'Masukkan angka bulat yang valid.';
                  }
                  if (_discountType == VoucherDiscountType.percentage) {
                    if (val < 1 || val > 100) {
                      return 'Persentase diskon harus antara 1% hingga 100%.';
                    }
                  } else {
                    if (val < 1000 || val > _maxAmountIdr) {
                      return 'Nominal diskon minimal Rp 1.000.';
                    }
                  }
                  return null;
                },
              ),
              if (_discountType == VoucherDiscountType.percentage) ...[
                const SizedBox(height: AppSpacing.smMd),
                TextFormField(
                  key: const Key('voucher_form_max_discount_field'),
                  controller: _maxDiscountController,
                  enabled: !_isSubmitting,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Maksimal Potongan Rp (Opsional)',
                    hintText: 'Kosongkan jika tanpa batas',
                  ),
                  validator: (raw) {
                    final trimmed = (raw ?? '').trim();
                    if (trimmed.isEmpty) {
                      return null;
                    }
                    final val = int.tryParse(trimmed);
                    if (val == null || val < 1000 || val > _maxAmountIdr) {
                      return 'Maksimal potongan minimal Rp 1.000.';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('voucher_form_min_purchase_field'),
                controller: _minPurchaseController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Minimal Belanja (Rp)',
                ),
                validator: (raw) {
                  final val = int.tryParse((raw ?? '').trim());
                  if (val == null || val < 0 || val > _maxAmountIdr) {
                    return 'Minimal belanja harus >= 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.smMd),
              TextFormField(
                key: const Key('voucher_form_quota_field'),
                controller: _quotaController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Kuota Pemakaian',
                  helperText: _isEdit && (widget.initial?.usedCount ?? 0) > 0
                      ? 'Minimal $minQuota (sudah terpakai ${widget.initial!.usedCount}x).'
                      : null,
                ),
                validator: (raw) {
                  final val = int.tryParse((raw ?? '').trim());
                  if (val == null || val < minQuota || val > 1000000) {
                    return 'Kuota harus antara $minQuota dan 1.000.000.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.smMd),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('voucher_form_starts_at_btn'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      ),
                      onPressed: _isSubmitting ? null : () => _pickDate(isStart: true),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mulai', style: AppTypography.caption),
                          Text(
                            _formatDateLabel(_startsAt),
                            style: AppTypography.tabularMeta.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('voucher_form_expires_at_btn'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      ),
                      onPressed: _isSubmitting ? null : () => _pickDate(isStart: false),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Berakhir', style: AppTypography.caption),
                          Text(
                            _formatDateLabel(_expiresAt),
                            style: AppTypography.tabularMeta.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktifkan Voucher'),
                value: _isActive,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _isActive = val),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('voucher_form_submit_btn'),
          style: ElevatedButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.canvasBg,
                  ),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
