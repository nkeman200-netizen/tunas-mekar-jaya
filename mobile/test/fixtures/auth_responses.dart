/// Fixture JSON terpusat 100% sinkron terhadap `docs/api/openapi.json` (Tag: Auth).
class AuthResponseFixtures {
  const AuthResponseFixtures._();

  static const String accessToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOjE1LCJyb2xlIjoiY3VzdG9tZXIiLCJ2ZXIiOjF9.sig_v1';
  static const String refreshedAccessToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOjE1LCJyb2xlIjoiY3VzdG9tZXIiLCJ2ZXIiOjJ9.sig_v2';
  static const String refreshToken =
      '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08';
  static const String rotatedRefreshToken =
      'a4f7c129771d4f28bb29d0a66c19e442f018b3c2d9a0e7715c12b4a8e9f01234';

  static const Map<String, dynamic> customerUserJson = {
    'id': 15,
    'name': 'Dewi Anggrek',
    'email': 'dewi.anggrek@example.com',
    'phone': null,
    'role': 'customer',
    'is_active': true,
    'created_at': '2026-12-04T10:00:00+07:00',
  };

  static const Map<String, dynamic> staffUserJson = {
    'id': 3,
    'name': 'Dimas Pratama',
    'email': 'dimas@tunasmekarjaya.id',
    'phone': '6281200001111',
    'role': 'staff',
    'is_active': true,
    'created_at': '2026-12-01T08:00:00+07:00',
  };

  static const Map<String, dynamic> ownerUserJson = {
    'id': 1,
    'name': 'Hendra Wijaya',
    'email': 'owner@tunasmekarjaya.id',
    'phone': '6281200000001',
    'role': 'owner',
    'is_active': true,
    'created_at': '2026-12-01T07:00:00+07:00',
  };

  static const Map<String, dynamic> invalidRoleUserJson = {
    'id': 99,
    'name': 'Role Ilegal',
    'email': 'ilegal@example.com',
    'phone': null,
    'role': 'superadmin',
    'is_active': true,
    'created_at': '2026-12-04T10:00:00+07:00',
  };

  static const Map<String, dynamic> invalidIsActiveUserJson = {
    'id': 98,
    'name': 'Bool Ilegal',
    'email': 'bool@example.com',
    'phone': null,
    'role': 'customer',
    'is_active': 1,
    'created_at': '2026-12-04T10:00:00+07:00',
  };

  static const Map<String, dynamic> tokenPairJson = {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'token_type': 'Bearer',
    'expires_in': 900,
  };

  static const Map<String, dynamic> rotatedTokenPairJson = {
    'access_token': refreshedAccessToken,
    'refresh_token': rotatedRefreshToken,
    'token_type': 'Bearer',
    'expires_in': 900,
  };

  static const Map<String, dynamic> registerSuccess201Json = {
    'status': 'success',
    'message': 'Registrasi berhasil.',
    'data': {
      'user': customerUserJson,
      ...tokenPairJson,
    },
    'links': {'self': '/api/v1/auth/register'},
  };

  static const Map<String, dynamic> loginSuccess200Json = {
    'status': 'success',
    'message': 'Login berhasil.',
    'data': {
      'user': customerUserJson,
      ...tokenPairJson,
    },
    'links': {'self': '/api/v1/auth/login'},
  };

  static const Map<String, dynamic> refreshSuccess200Json = {
    'status': 'success',
    'message': 'Token berhasil diperbarui.',
    'data': {
      'user': customerUserJson,
      ...rotatedTokenPairJson,
    },
    'links': {'self': '/api/v1/auth/refresh'},
  };

  static const Map<String, dynamic> meSuccess200Json = {
    'status': 'success',
    'message': 'Profil pengguna aktif.',
    'data': customerUserJson,
    'links': {'self': '/api/v1/auth/me'},
  };

  static const Map<String, dynamic> forgotPasswordSuccess200Json = {
    'status': 'success',
    'message': 'Jika email terdaftar dan aktif, kode OTP reset kata sandi telah dikirimkan.',
    'data': null,
    'links': {'self': '/api/v1/auth/forgot-password'},
  };

  static const Map<String, dynamic> resetPasswordSuccess200Json = {
    'status': 'success',
    'message': 'Kata sandi berhasil diatur ulang. Silakan login kembali dengan kata sandi baru Anda.',
    'data': null,
    'links': {'self': '/api/v1/auth/reset-password'},
  };

  static const Map<String, dynamic> changePasswordSuccess200Json = {
    'status': 'success',
    'message': 'Kata sandi berhasil diperbarui.',
    'data': rotatedTokenPairJson,
    'links': {'self': '/api/v1/auth/password'},
  };

  static const Map<String, dynamic> logoutSuccess200Json = {
    'status': 'success',
    'message': 'Logout berhasil.',
    'data': null,
    'links': {'self': '/api/v1/auth/logout'},
  };

  static const Map<String, dynamic> error401TokenExpiredJson = {
    'status': 'error',
    'code': 'TOKEN_EXPIRED',
    'message': 'Sesi akses telah kedaluwarsa.',
    'errors': null,
  };

  static const Map<String, dynamic> error401TokenInvalidJson = {
    'status': 'error',
    'code': 'TOKEN_INVALID',
    'message': 'Token autentikasi tidak valid atau telah dicabut.',
    'errors': null,
  };

  static const Map<String, dynamic> error401InvalidCredentialsJson = {
    'status': 'error',
    'code': 'INVALID_CREDENTIALS',
    'message': 'Email atau kata sandi salah.',
    'errors': null,
  };

  static const Map<String, dynamic> error401AccountInactiveJson = {
    'status': 'error',
    'code': 'ACCOUNT_INACTIVE',
    'message': 'Akun Anda sedang dinonaktifkan. Hubungi pengelola toko.',
    'errors': null,
  };

  static const Map<String, dynamic> error401RefreshReusedJson = {
    'status': 'error',
    'code': 'REFRESH_TOKEN_REUSED',
    'message': 'Refresh token terdeteksi dipakai ulang. Seluruh sesi aktif Anda telah dicabut demi keamanan.',
    'errors': null,
  };

  static const Map<String, dynamic> error401RefreshInvalidJson = {
    'status': 'error',
    'code': 'REFRESH_TOKEN_INVALID',
    'message': 'Refresh token tidak valid atau sudah kedaluwarsa.',
    'errors': null,
  };

  static const Map<String, dynamic> error401UnauthorizedJson = {
    'status': 'error',
    'code': 'UNAUTHORIZED',
    'message': 'Token autentikasi wajib disertakan.',
    'errors': null,
  };

  static const Map<String, dynamic> error403ForbiddenJson = {
    'status': 'error',
    'code': 'FORBIDDEN',
    'message': 'Anda tidak memiliki hak akses untuk sumber daya ini.',
    'errors': null,
  };

  static const Map<String, dynamic> error422RegisterJson = {
    'status': 'error',
    'code': 'VALIDATION_ERROR',
    'message': 'Permintaan tidak valid. Periksa kembali field input Anda.',
    'errors': {
      'email': 'Email sudah terdaftar.',
    },
  };

  static const Map<String, dynamic> error422ChangePasswordJson = {
    'status': 'error',
    'code': 'VALIDATION_ERROR',
    'message': 'Kata sandi saat ini tidak sesuai.',
    'errors': {
      'current_password': 'Kata sandi saat ini salah.',
    },
  };

  static const Map<String, dynamic> error429RateLimitJson = {
    'status': 'error',
    'code': 'RATE_LIMIT_EXCEEDED',
    'message': 'Terlalu banyak percobaan login gagal. Silakan coba lagi dalam 60 detik.',
    'errors': null,
  };

  static const Map<String, dynamic> error503SmtpUnavailableJson = {
    'status': 'error',
    'code': 'SERVICE_UNAVAILABLE',
    'message': 'Layanan pengiriman email OTP sedang tidak tersedia. Silakan coba lagi beberapa saat.',
    'errors': null,
  };
}
