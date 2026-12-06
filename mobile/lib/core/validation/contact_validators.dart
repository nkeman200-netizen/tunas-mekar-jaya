/// Validator form dengan paritas aturan backend CI4 (`ProfileValidationRules` & `AddressValidationRules`).
class ContactValidators {
  const ContactValidators._();

  static final RegExp _singleLineNoCtrl = RegExp(r'^[^\r\n\x00-\x1F\x7F]+$');
  static final RegExp _multiLineNoCtrl = RegExp(r'^[^\x00-\x08\x0B\x0C\x0E-\x1F\x7F]+$');
  static final RegExp _phonePattern = RegExp(r'^(?=(?:\D*\d){8,})\+?[0-9\s\-()]{8,20}$');
  static final RegExp _postalPattern = RegExp(r'^\d{5}$');

  static String? validateRequiredName(String? value, {String label = 'Nama'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$label wajib diisi.';
    }
    if (trimmed.length < 2) {
      return '$label minimal 2 karakter.';
    }
    if (trimmed.length > 120) {
      return '$label maksimal 120 karakter.';
    }
    if (!_singleLineNoCtrl.hasMatch(trimmed)) {
      return '$label mengandung karakter yang tidak diizinkan.';
    }
    return null;
  }

  static String? validatePhone(String? value, {bool required = false}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'Nomor telepon wajib diisi.' : null;
    }
    if (trimmed.length < 8 || trimmed.length > 20 || !_phonePattern.hasMatch(trimmed)) {
      return 'Nomor telepon minimal 8 digit angka yang valid.';
    }
    return null;
  }

  static String? validateOptionalText(
    String? value, {
    required String fieldLabel,
    required int maxLength,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.length > maxLength) {
      return '$fieldLabel maksimal $maxLength karakter.';
    }
    if (!_singleLineNoCtrl.hasMatch(trimmed)) {
      return '$fieldLabel tidak boleh mengandung baris baru atau karakter kontrol.';
    }
    return null;
  }

  static String? validatePostalCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (!_postalPattern.hasMatch(trimmed)) {
      return 'Kode pos wajib tepat 5 digit angka.';
    }
    return null;
  }

  static String? validateFullAddress(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Alamat lengkap wajib diisi.';
    }
    if (trimmed.length < 5) {
      return 'Alamat lengkap minimal 5 karakter.';
    }
    if (trimmed.length > 1000) {
      return 'Alamat lengkap maksimal 1000 karakter.';
    }
    if (!_multiLineNoCtrl.hasMatch(trimmed)) {
      return 'Alamat lengkap mengandung karakter yang tidak diizinkan.';
    }
    return null;
  }
}
