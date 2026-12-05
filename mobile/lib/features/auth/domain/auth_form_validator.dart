/// Validator form autentikasi dengan paritas penuh terhadap `AuthValidationRules.php`.
class AuthFormValidator {
  const AuthFormValidator._();

  static final RegExp _controlCharsRegex = RegExp(r'[\r\n\x00-\x1F\x7F]');
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9.!#$%&*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$',
  );
  static final RegExp _otpRegex = RegExp(r'^\d{6}$');

  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (trimmed.length < 2) {
      return 'Nama lengkap minimal 2 karakter.';
    }
    if (trimmed.length > 120) {
      return 'Nama lengkap maksimal 120 karakter.';
    }
    if (_controlCharsRegex.hasMatch(trimmed)) {
      return 'Nama lengkap mengandung karakter tidak valid.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (trimmed.length > 191 || !_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  /// Password TIDAK di-trim agar konsisten dengan bcrypt/Argon2id & backend CI4.
  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (value.length > 72) {
      return 'Kata sandi maksimal 72 karakter.';
    }
    return null;
  }

  /// Password baru TIDAK di-trim (8–72 karakter).
  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (value.length < 8) {
      return 'Kata sandi minimal 8 karakter.';
    }
    if (value.length > 72) {
      return 'Kata sandi maksimal 72 karakter.';
    }
    return null;
  }

  static String? validateOtp(String? value) {
    if (value == null || !_otpRegex.hasMatch(value)) {
      return 'Masukkan tepat 6 digit kode OTP.';
    }
    return null;
  }
}
