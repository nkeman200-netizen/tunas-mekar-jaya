import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _iNullable(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _b(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final lower = v.toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

DateTime _dt(dynamic v) {
  if (v is String) {
    return DateTime.tryParse(v)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

DateTime? _dtNullable(dynamic v) {
  if (v is String && v.trim().isNotEmpty) {
    return DateTime.tryParse(v)?.toUtc();
  }
  return null;
}

String? _strNullable(dynamic v) {
  if (v is String) {
    final trimmed = v.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

class OwnerVoucherModel extends OwnerVoucher {
  const OwnerVoucherModel({
    required super.id,
    required super.code,
    required super.name,
    super.description,
    required super.discountType,
    required super.discountValue,
    super.maxDiscountAmount,
    required super.minPurchase,
    required super.quota,
    required super.usedCount,
    required super.remainingQuota,
    required super.startsAt,
    required super.expiresAt,
    required super.isActive,
    required super.isExpired,
    super.createdBy,
    super.createdAt,
    super.updatedAt,
  });

  factory OwnerVoucherModel.fromJson(Map<String, dynamic> j) {
    return OwnerVoucherModel(
      id: _i(j['id']),
      code: (j['code']?.toString() ?? '').toUpperCase(),
      name: j['name']?.toString() ?? '',
      description: _strNullable(j['description']),
      discountType: VoucherDiscountType.fromApi(j['discount_type']?.toString()),
      discountValue: _i(j['discount_value']),
      maxDiscountAmount: _iNullable(j['max_discount_amount']),
      minPurchase: _i(j['min_purchase']),
      quota: _i(j['quota']),
      usedCount: _i(j['used_count']),
      remainingQuota: _i(j['remaining_quota']),
      startsAt: _dt(j['starts_at']),
      expiresAt: _dt(j['expires_at']),
      isActive: _b(j['is_active']),
      isExpired: _b(j['is_expired']),
      createdBy: _iNullable(j['created_by']),
      createdAt: _dtNullable(j['created_at']),
      updatedAt: _dtNullable(j['updated_at']),
    );
  }
}

class PaginatedOwnerVouchersModel extends PaginatedOwnerVouchers {
  const PaginatedOwnerVouchersModel({
    required super.items,
    required super.page,
    required super.perPage,
    required super.total,
    required super.totalPages,
  });

  factory PaginatedOwnerVouchersModel.fromRootJson(Map<String, dynamic> root) {
    final rawList = root['data'];
    final items = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(OwnerVoucherModel.fromJson)
            .toList(growable: false)
        : const <OwnerVoucher>[];
    final meta = root['meta'] is Map<String, dynamic>
        ? root['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedOwnerVouchersModel(
      items: items,
      page: _i(meta['page'], 1),
      perPage: _i(meta['perPage'] ?? meta['per_page'], 20),
      total: _i(meta['total'], items.length),
      totalPages: _i(meta['totalPages'] ?? meta['total_pages'], 1),
    );
  }
}

class CustomerVoucherInfoModel extends CustomerVoucherInfo {
  const CustomerVoucherInfoModel({
    required super.code,
    required super.name,
    super.description,
    required super.discountType,
    required super.discountValue,
    super.maxDiscountAmount,
    required super.minPurchase,
    super.expiresAt,
  });

  factory CustomerVoucherInfoModel.fromJson(Map<String, dynamic> j) {
    return CustomerVoucherInfoModel(
      code: (j['code']?.toString() ?? '').toUpperCase(),
      name: j['name']?.toString() ?? '',
      description: _strNullable(j['description']),
      discountType: VoucherDiscountType.fromApi(j['discount_type']?.toString()),
      discountValue: _i(j['discount_value']),
      maxDiscountAmount: _iNullable(j['max_discount_amount']),
      minPurchase: _i(j['min_purchase']),
      expiresAt: _dtNullable(j['expires_at']),
    );
  }
}

class CheckoutVoucherValidationModel extends CheckoutVoucherValidation {
  const CheckoutVoucherValidationModel({
    required super.valid,
    required super.voucher,
    required super.subtotal,
    required super.discountAmount,
    required super.estimatedTotalBeforeDiscount,
    required super.estimatedTotalAfterDiscount,
  });

  factory CheckoutVoucherValidationModel.fromJson(Map<String, dynamic> j) {
    final voucherMap = j['voucher'] is Map<String, dynamic>
        ? j['voucher'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return CheckoutVoucherValidationModel(
      valid: _b(j['valid'], true),
      voucher: CustomerVoucherInfoModel.fromJson(voucherMap),
      subtotal: _i(j['subtotal']),
      discountAmount: _i(j['discount_amount']),
      estimatedTotalBeforeDiscount: _i(j['estimated_total_before_discount']),
      estimatedTotalAfterDiscount: _i(j['estimated_total_after_discount']),
    );
  }
}
