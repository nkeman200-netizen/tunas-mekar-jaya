class VouchersFixtures {
  const VouchersFixtures._();

  static const ownerVoucherFixedJson = <String, dynamic>{
    'id': 10,
    'code': 'PANEN20K',
    'name': 'Potongan Panen Baru',
    'description': 'Diskon nominal Rp 20.000 untuk belanja min Rp 100.000',
    'discount_type': 'fixed',
    'discount_value': 20000,
    'max_discount_amount': null,
    'min_purchase': 100000,
    'quota': 50,
    'used_count': 12,
    'remaining_quota': 38,
    'starts_at': '2026-12-01T00:00:00Z',
    'expires_at': '2026-12-31T16:59:59Z',
    'is_active': true,
    'is_expired': false,
    'created_by': 2,
    'created_at': '2026-12-01T08:00:00Z',
    'updated_at': '2026-12-02T09:00:00Z',
  };

  static const ownerVoucherPercentJson = <String, dynamic>{
    'id': 11,
    'code': 'HEMAT15',
    'name': 'Diskon Desember 15%',
    'description': null,
    'discount_type': 'percentage',
    'discount_value': 15,
    'max_discount_amount': 30000,
    'min_purchase': 50000,
    'quota': 100,
    'used_count': 0,
    'remaining_quota': 100,
    'starts_at': '2026-12-01T00:00:00Z',
    'expires_at': '2026-12-25T16:59:59Z',
    'is_active': false,
    'is_expired': false,
    'created_by': 2,
    'created_at': '2026-12-01T08:00:00Z',
    'updated_at': '2026-12-01T08:00:00Z',
  };

  static const ownerVoucherExpiredJson = <String, dynamic>{
    'id': 12,
    'code': 'LAMA10',
    'name': 'Promo Bulan Lalu',
    'description': 'Sudah berakhir',
    'discount_type': 'fixed',
    'discount_value': 10000,
    'max_discount_amount': null,
    'min_purchase': 0,
    'quota': 20,
    'used_count': 20,
    'remaining_quota': 0,
    'starts_at': '2026-10-01T00:00:00Z',
    'expires_at': '2026-11-01T16:59:59Z',
    'is_active': true,
    'is_expired': true,
    'created_by': 2,
    'created_at': '2026-10-01T08:00:00Z',
    'updated_at': '2026-11-01T08:00:00Z',
  };

  static const ownerVoucherListEnvelope = <String, dynamic>{
    'success': true,
    'message': 'Daftar voucher berhasil dimuat.',
    'data': [
      ownerVoucherFixedJson,
      ownerVoucherPercentJson,
      ownerVoucherExpiredJson,
    ],
    'meta': {
      'page': 1,
      'perPage': 20,
      'total': 3,
      'totalPages': 1,
    },
  };

  static const checkoutValidationEnvelope = <String, dynamic>{
    'success': true,
    'message': 'Voucher valid dan siap digunakan.',
    'data': {
      'valid': true,
      'voucher': {
        'code': 'PANEN20K',
        'name': 'Potongan Panen Baru',
        'description': 'Diskon nominal Rp 20.000 untuk belanja min Rp 100.000',
        'discount_type': 'fixed',
        'discount_value': 20000,
        'max_discount_amount': null,
        'min_purchase': 100000,
        'expires_at': '2026-12-31T16:59:59Z',
      },
      'subtotal': 125000,
      'discount_amount': 20000,
      'estimated_total_before_discount': 142000,
      'estimated_total_after_discount': 122000,
    },
  };
}
