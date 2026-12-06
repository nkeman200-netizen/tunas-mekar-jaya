abstract final class AdminProductValidators {
  static String? name(String? v) {
    final len = (v ?? '').trim().length;
    if (len < 2) {
      return 'Nama produk minimal 2 karakter.';
    }
    if (len > 160) {
      return 'Nama produk maksimal 160 karakter.';
    }
    return null;
  }

  static String? price(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null || n < 100) {
      return 'Min. Rp100';
    }
    if (n > 1000000000) {
      return 'Maks. Rp1M';
    }
    return null;
  }

  static String? stock(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null || n < 0) {
      return 'Min. 0';
    }
    if (n > 1000000) {
      return 'Maks. 1.000.000';
    }
    return null;
  }

  static String? weightGrams(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null || n < 1) {
      return 'Minimal 1 gram.';
    }
    if (n > 1000000) {
      return 'Maksimal 1.000.000 gram.';
    }
    return null;
  }

  static String? description(String? v) {
    final len = (v ?? '').trim().length;
    if (len < 5) {
      return 'Deskripsi minimal 5 karakter.';
    }
    if (len > 5000) {
      return 'Deskripsi maksimal 5000 karakter.';
    }
    return null;
  }
}
