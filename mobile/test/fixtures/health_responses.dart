/// Fixture JSON terpusat yang 100% sinkron dengan `docs/api/openapi.json`.
class HealthResponseFixtures {
  const HealthResponseFixtures._();

  static const Map<String, dynamic> healthSuccessJson = {
    'status': 'success',
    'message': 'Tunas Mekar Jaya API is healthy',
    'data': {
      'service': 'tunas-mekar-jaya-api',
      'version': '1.0.0',
      'timestamp': '2026-12-01T09:00:00+07:00',
    },
    'links': {
      'self': '/api/v1/health',
    },
  };

  static const Map<String, dynamic> error404Json = {
    'status': 'error',
    'code': 'NOT_FOUND',
    'message': 'Sumber daya tidak ditemukan.',
    'errors': null,
  };

  static const Map<String, dynamic> error422Json = {
    'status': 'error',
    'code': 'VALIDATION_ERROR',
    'message': 'Permintaan tidak valid. Periksa kembali field input Anda.',
    'errors': {
      'email': 'Format email tidak valid.',
    },
  };

  static const Map<String, dynamic> error429Json = {
    'status': 'error',
    'code': 'RATE_LIMIT_EXCEEDED',
    'message': 'Terlalu banyak permintaan. Silakan coba lagi dalam 60 detik.',
    'errors': null,
  };

  static const Map<String, dynamic> error500Json = {
    'status': 'error',
    'code': 'INTERNAL_SERVER_ERROR',
    'message': 'Terjadi kesalahan internal pada server.',
    'errors': null,
  };

  static const Map<String, dynamic> error503Json = {
    'status': 'error',
    'code': 'SERVICE_UNAVAILABLE',
    'message': 'Layanan database sementara tidak tersedia.',
    'errors': null,
  };
}
