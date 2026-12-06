class PaymentFixtures {
  const PaymentFixtures._();

  static const Map<String, dynamic> waitingOrderJson = {
    'id': 42,
    'order_code': 'TMJ-20261207-ABCD1234',
    'midtrans_order_id': 'TMJ-20261207-ABCD1234',
    'payment_attempt': 1,
    'user_id': 7,
    'fulfillment_method': 'expedition',
    'status': 'pending_payment',
    'payment_status': 'unpaid',
    'refund_status': null,
    'subtotal': 150000,
    'shipping_cost': 18000,
    'protective_packaging_fee': 5000,
    'discount_amount': 0,
    'voucher_code': null,
    'total_amount': 173000,
    'total_weight_grams': 800,
    'courier_code': 'jne',
    'courier_name': 'JNE',
    'courier_service': 'REG',
    'courier_etd': '2-3 day',
    'tracking_number': null,
    'shipping_address': {
      'recipient_name': 'Rina Sari',
      'recipient_phone': '081234567890',
      'province_id': 10,
      'province_name': 'Jawa Tengah',
      'city_id': 105,
      'city_name': 'Banyumas',
      'subdistrict_id': 305,
      'subdistrict_name': 'Purwokerto Utara',
      'postal_code': '53122',
      'full_address': 'Jl. HR Bunyamin No. 12',
    },
    'handling_notes': 'Letakkan di tempat teduh',
    'snap_token': 'snap-token-abc',
    'snap_redirect_url': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-token-abc',
    'payment_type': null,
    'expires_at': '2026-12-07T03:00:00Z',
    'paid_at': null,
    'cancelled_at': null,
    'cancellation_reason': null,
    'created_at': '2026-12-07T02:00:00Z',
    'updated_at': '2026-12-07T02:00:00Z',
    'items': [
      {
        'id': 1,
        'product_id': 10,
        'product_name': 'Monstera Deliciosa King',
        'product_slug': 'monstera-deliciosa-king',
        'product_image_url': null,
        'unit_price': 150000,
        'weight_grams': 800,
        'butuh_kemasan_protektif': true,
        'packaging_fee_per_unit': 5000,
        'quantity': 1,
        'line_subtotal': 150000,
        'line_packaging_fee': 5000,
      },
    ],
  };

  static final Map<String, dynamic> paidOrderJson = {
    ...waitingOrderJson,
    'status': 'processing',
    'payment_status': 'paid',
    'payment_type': 'qris',
    'paid_at': '2026-12-07T02:05:00Z',
  };

  static final Map<String, dynamic> failedRetryableOrderJson = {
    ...waitingOrderJson,
    'status': 'pending_payment',
    'payment_status': 'failed',
    'payment_type': 'credit_card',
  };

  static final Map<String, dynamic> retriedAttempt2OrderJson = {
    ...waitingOrderJson,
    'midtrans_order_id': 'TMJ-20261207-ABCD1234-R2',
    'payment_attempt': 2,
    'status': 'pending_payment',
    'payment_status': 'unpaid',
    'snap_token': 'snap-token-r2',
    'snap_redirect_url': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-token-r2',
  };

  static final Map<String, dynamic> expiredOrderJson = {
    ...waitingOrderJson,
    'status': 'cancelled',
    'payment_status': 'expired',
    'cancelled_at': '2026-12-07T03:00:05Z',
    'cancellation_reason': 'Melewati batas waktu pembayaran 1 jam.',
  };

  static final Map<String, dynamic> latePaymentRefundPendingJson = {
    ...expiredOrderJson,
    'payment_status': 'paid',
    'refund_status': 'pending',
    'payment_type': 'bank_transfer',
    'paid_at': '2026-12-07T03:00:15Z',
  };
}
