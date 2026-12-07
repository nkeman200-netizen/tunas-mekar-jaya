class NotificationsFixtures {
  const NotificationsFixtures._();

  static const Map<String, dynamic> deviceTokenRegisterSuccessJson = {
    'status': 'success',
    'message': 'Token perangkat berhasil didaftarkan.',
    'data': {
      'id': 12,
      'platform': 'android',
      'device_name': 'Pixel 7 API 36',
      'is_active': true,
      'last_seen_at': '2026-12-07T05:15:00+00:00',
    },
    'links': {'self': '/api/v1/device-tokens'},
  };

  static const Map<String, dynamic> deviceTokenDeactivateSuccessJson = {
    'status': 'success',
    'message': 'Token perangkat berhasil dinonaktifkan.',
    'data': {'deactivated': true},
    'links': {'self': '/api/v1/device-tokens'},
  };

  static const Map<String, dynamic> unreadCountJson = {
    'status': 'success',
    'message': 'Jumlah notifikasi belum dibaca berhasil diambil.',
    'data': {'unread_count': 3},
    'links': {'self': '/api/v1/notifications/unread-count'},
  };

  static const Map<String, dynamic> unreadCustomerNotificationJson = {
    'id': 101,
    'order_id': 42,
    'type': 'order_shipped',
    'title': 'Pesanan Dikirim (TMJ-2026-0042)',
    'body': 'Pesanan TMJ-2026-0042 sedang dikirim dengan nomor resi JNE-998877.',
    'data': {
      'order_id': '42',
      'order_code': 'TMJ-2026-0042',
      'status': 'shipped',
      'deep_link': '/orders/42',
      'tracking_number': 'JNE-998877',
    },
    'is_read': false,
    'read_at': null,
    'created_at': '2026-12-07T05:20:00+00:00',
  };

  static const Map<String, dynamic> readCustomerNotificationJson = {
    'id': 100,
    'order_id': 42,
    'type': 'payment_paid',
    'title': 'Pembayaran Diterima (TMJ-2026-0042)',
    'body': 'Pembayaran untuk pesanan TMJ-2026-0042 telah dikonfirmasi. Pesanan sedang diproses toko.',
    'data': {
      'order_id': '42',
      'order_code': 'TMJ-2026-0042',
      'status': 'processing',
      'deep_link': '/orders/42',
    },
    'is_read': true,
    'read_at': '2026-12-07T05:10:00+00:00',
    'created_at': '2026-12-07T05:00:00+00:00',
  };

  static const Map<String, dynamic> ownerCancelReqNotificationJson = {
    'id': 105,
    'order_id': 55,
    'type': 'cancellation_requested',
    'title': 'Pengajuan Batal Pesanan TMJ-2026-0055',
    'body': 'Pelanggan mengajukan pembatalan untuk pesanan TMJ-2026-0055. Alasan: Salah pilih alamat.',
    'data': {
      'order_id': '55',
      'order_code': 'TMJ-2026-0055',
      'status': 'cancel_requested',
      'deep_link': '/admin/owner/cancellations',
    },
    'is_read': false,
    'read_at': null,
    'created_at': '2026-12-07T05:25:00+00:00',
  };

  static const Map<String, dynamic> paginatedNotificationsJson = {
    'status': 'success',
    'message': 'Daftar notifikasi berhasil diambil.',
    'data': [
      unreadCustomerNotificationJson,
      readCustomerNotificationJson,
    ],
    'meta': {
      'page': 1,
      'perPage': 20,
      'total': 2,
      'totalPages': 1,
    },
    'links': {'self': '/api/v1/notifications'},
  };

  static const Map<String, dynamic> markReadSuccessJson = {
    'status': 'success',
    'message': 'Notifikasi ditandai sudah dibaca.',
    'data': {
      'notification': {
        'id': 101,
        'order_id': 42,
        'type': 'order_shipped',
        'title': 'Pesanan Dikirim (TMJ-2026-0042)',
        'body': 'Pesanan TMJ-2026-0042 sedang dikirim dengan nomor resi JNE-998877.',
        'data': {
          'order_id': '42',
          'order_code': 'TMJ-2026-0042',
          'status': 'shipped',
          'deep_link': '/orders/42',
        },
        'is_read': true,
        'read_at': '2026-12-07T05:30:00+00:00',
        'created_at': '2026-12-07T05:20:00+00:00',
      },
      'unread_count': 2,
    },
    'links': {'self': '/api/v1/notifications/101/read'},
  };

  static const Map<String, dynamic> markAllReadSuccessJson = {
    'status': 'success',
    'message': 'Semua notifikasi ditandai sudah dibaca.',
    'data': {
      'updated_count': 2,
      'unread_count': 0,
    },
    'links': {'self': '/api/v1/notifications/read-all'},
  };
}
