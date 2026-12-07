import 'payment_fixtures.dart';

class OrdersFixtures {
  const OrdersFixtures._();

  static final Map<String, dynamic> unpaidOrderJson = {
    ...PaymentFixtures.waitingOrderJson,
    'shipped_at': null,
    'completed_at': null,
    'cancellation_requested_at': null,
    'customer': null,
  };

  static final Map<String, dynamic> processingPickupOrderJson = {
    ...PaymentFixtures.paidOrderJson,
    'id': 43,
    'order_code': 'TMJ-20261207-PICKUP43',
    'fulfillment_method': 'pickup',
    'status': 'processing',
    'payment_status': 'paid',
    'shipping_cost': 0,
    'courier_code': null,
    'courier_name': null,
    'courier_service': null,
    'courier_etd': null,
    'shipping_address': null,
    'snap_token': null,
    'snap_redirect_url': null,
    'total_amount': 155000,
    'shipped_at': null,
    'completed_at': null,
    'cancellation_requested_at': null,
    'customer': null,
  };

  static final Map<String, dynamic> shippedExpeditionOrderJson = {
    ...PaymentFixtures.paidOrderJson,
    'id': 44,
    'order_code': 'TMJ-20261207-SHIP0044',
    'status': 'shipped',
    'tracking_number': 'JP-99887766',
    'snap_token': null,
    'snap_redirect_url': null,
    'shipped_at': '2026-12-07T04:00:00Z',
    'completed_at': null,
    'cancellation_requested_at': null,
    'customer': null,
  };

  static final Map<String, dynamic> completedOrderJson = {
    ...shippedExpeditionOrderJson,
    'id': 45,
    'order_code': 'TMJ-20261207-DONE0045',
    'status': 'completed',
    'completed_at': '2026-12-07T08:00:00Z',
  };

  static final Map<String, dynamic> cancelRequestedAdminOrderJson = {
    ...PaymentFixtures.paidOrderJson,
    'id': 46,
    'order_code': 'TMJ-20261207-CANC0046',
    'status': 'cancel_requested',
    'cancellation_reason': 'Ingin mengganti varian pot sebelum dikirim',
    'cancellation_requested_at': '2026-12-07T03:30:00Z',
    'snap_token': null,
    'snap_redirect_url': null,
    'shipped_at': null,
    'completed_at': null,
    'customer': {
      'id': 7,
      'name': 'Rina Sari',
      'email': 'rina@contoh.id',
      'phone': '081234567890',
    },
  };

  static final Map<String, dynamic> adminProcessingExpeditionJson = {
    ...PaymentFixtures.paidOrderJson,
    'id': 47,
    'order_code': 'TMJ-20261207-ADM0047',
    'status': 'processing',
    'snap_token': null,
    'snap_redirect_url': null,
    'shipped_at': null,
    'completed_at': null,
    'cancellation_requested_at': null,
    'customer': {
      'id': 7,
      'name': 'Rina Sari',
      'email': 'rina@contoh.id',
      'phone': '081234567890',
    },
  };

  static const Map<String, dynamic> buyAgainPartialResultJson = {
    'added_items': [
      {
        'product_id': 10,
        'product_name': 'Monstera Deliciosa King',
        'quantity_requested': 2,
        'quantity_added': 1,
        'cart_quantity': 2,
        'capped': true,
      },
    ],
    'skipped_items': [
      {
        'product_id': 18,
        'product_name': 'Alocasia Dragon Scale',
        'quantity_requested': 1,
        'reason_code': 'PRODUCT_ARCHIVED',
        'reason': 'Produk sudah diarsipkan atau dihapus.',
      },
    ],
    'cart': {
      'items': [
        {
          'id': 91,
          'product_id': 10,
          'product_name': 'Monstera Deliciosa King',
          'product_slug': 'monstera-deliciosa-king',
          'product_image_url': null,
          'unit_price': 150000,
          'stock': 2,
          'weight_grams': 800,
          'butuh_kemasan_protektif': true,
          'quantity': 2,
          'line_subtotal': 300000,
          'is_available': true,
        },
      ],
      'total_items': 1,
      'total_quantity': 2,
      'subtotal': 300000,
    },
  };

  static final Map<String, dynamic> instantCancelledUnpaidOrderJson = {
    ...unpaidOrderJson,
    'status': 'cancelled',
    'payment_status': 'cancelled',
    'refund_status': null,
    'snap_token': null,
    'snap_redirect_url': null,
    'cancelled_at': '2026-12-07T03:00:00Z',
    'cancellation_reason': 'Dibatalkan oleh pelanggan sebelum pembayaran.',
  };

  static final Map<String, dynamic> approvedRefundPendingOrderJson = {
    ...cancelRequestedAdminOrderJson,
    'status': 'cancelled',
    'payment_status': 'paid',
    'refund_status': 'pending',
    'cancelled_at': '2026-12-07T04:10:00Z',
    'cancellation_reviewed_by': 2,
    'cancellation_reviewed_at': '2026-12-07T04:10:00Z',
  };

  static final Map<String, dynamic> refundCompletedOrderJson = {
    ...approvedRefundPendingOrderJson,
    'id': 48,
    'order_code': 'TMJ-20261207-RFND0048',
    'refund_status': 'completed',
  };

  static final Map<String, dynamic> rejectedProcessingOrderJson = {
    ...processingPickupOrderJson,
    'cancellation_reason': 'Salah pilih ukuran pot',
    'cancellation_requested_at': '2026-12-07T03:30:00Z',
    'cancellation_reviewed_by': 2,
    'cancellation_reviewed_at': '2026-12-07T04:05:00Z',
  };
}
