import 'package:equatable/equatable.dart';

enum VoucherDiscountType {
  fixed('fixed', 'Nominal (Rp)'),
  percentage('percentage', 'Persentase (%)');

  const VoucherDiscountType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static VoucherDiscountType fromApi(String? raw) {
    return raw == 'percentage'
        ? VoucherDiscountType.percentage
        : VoucherDiscountType.fixed;
  }
}

enum OwnerVoucherFilter {
  all('all', 'Semua'),
  active('active', 'Aktif'),
  inactive('inactive', 'Nonaktif'),
  expired('expired', 'Kedaluwarsa');

  const OwnerVoucherFilter(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class OwnerVoucher extends Equatable {
  const OwnerVoucher({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.maxDiscountAmount,
    required this.minPurchase,
    required this.quota,
    required this.usedCount,
    required this.remainingQuota,
    required this.startsAt,
    required this.expiresAt,
    required this.isActive,
    required this.isExpired,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String code;
  final String name;
  final String? description;
  final VoucherDiscountType discountType;
  final int discountValue;
  final int? maxDiscountAmount;
  final int minPurchase;
  final int quota;
  final int usedCount;
  final int remainingQuota;
  final DateTime startsAt;
  final DateTime expiresAt;
  final bool isActive;
  final bool isExpired;
  final int? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [
        id,
        code,
        name,
        description,
        discountType,
        discountValue,
        maxDiscountAmount,
        minPurchase,
        quota,
        usedCount,
        remainingQuota,
        startsAt,
        expiresAt,
        isActive,
        isExpired,
        createdBy,
        createdAt,
        updatedAt,
      ];
}

class VoucherUpsertInput extends Equatable {
  const VoucherUpsertInput({
    required this.code,
    required this.name,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.maxDiscountAmount,
    required this.minPurchase,
    required this.quota,
    required this.startsAt,
    required this.expiresAt,
    required this.isActive,
  });

  final String code;
  final String name;
  final String? description;
  final VoucherDiscountType discountType;
  final int discountValue;
  final int? maxDiscountAmount;
  final int minPurchase;
  final int quota;
  final DateTime startsAt;
  final DateTime expiresAt;
  final bool isActive;

  Map<String, dynamic> toJson() {
    final trimmedDesc = description?.trim();
    return <String, dynamic>{
      'code': code.trim().toUpperCase(),
      'name': name.trim(),
      'description': (trimmedDesc == null || trimmedDesc.isEmpty) ? null : trimmedDesc,
      'discount_type': discountType.apiValue,
      'discount_value': discountValue,
      'max_discount_amount':
          discountType == VoucherDiscountType.fixed ? null : maxDiscountAmount,
      'min_purchase': minPurchase,
      'quota': quota,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'is_active': isActive,
    };
  }

  @override
  List<Object?> get props => [
        code,
        name,
        description,
        discountType,
        discountValue,
        maxDiscountAmount,
        minPurchase,
        quota,
        startsAt,
        expiresAt,
        isActive,
      ];
}

class PaginatedOwnerVouchers extends Equatable {
  const PaginatedOwnerVouchers({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<OwnerVoucher> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}

class CustomerVoucherInfo extends Equatable {
  const CustomerVoucherInfo({
    required this.code,
    required this.name,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.maxDiscountAmount,
    required this.minPurchase,
    this.expiresAt,
  });

  final String code;
  final String name;
  final String? description;
  final VoucherDiscountType discountType;
  final int discountValue;
  final int? maxDiscountAmount;
  final int minPurchase;
  final DateTime? expiresAt;

  @override
  List<Object?> get props => [
        code,
        name,
        description,
        discountType,
        discountValue,
        maxDiscountAmount,
        minPurchase,
        expiresAt,
      ];
}

class CheckoutVoucherValidation extends Equatable {
  const CheckoutVoucherValidation({
    required this.valid,
    required this.voucher,
    required this.subtotal,
    required this.discountAmount,
    required this.estimatedTotalBeforeDiscount,
    required this.estimatedTotalAfterDiscount,
  });

  final bool valid;
  final CustomerVoucherInfo voucher;
  final int subtotal;
  final int discountAmount;
  final int estimatedTotalBeforeDiscount;
  final int estimatedTotalAfterDiscount;

  @override
  List<Object?> get props => [
        valid,
        voucher,
        subtotal,
        discountAmount,
        estimatedTotalBeforeDiscount,
        estimatedTotalAfterDiscount,
      ];
}
