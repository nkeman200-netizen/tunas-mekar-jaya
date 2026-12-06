import 'package:tunas_mekar_jaya/core/router/app_routes.dart';

const Set<String> _allowedCustomerRedirects = {
  AppRoutes.home,
  AppRoutes.explore,
  AppRoutes.favorites,
  AppRoutes.orders,
  AppRoutes.account,
  AppRoutes.cart,
  AppRoutes.notifications,
};

final RegExp _productDetailRedirectRegex = RegExp(r'^/products/[a-zA-Z0-9_-]+$');

/// Membersihkan parameter `?redirect=...` dengan whitelist eksak Etalase Customer (2A).
/// Menolak open-redirect (`https://`, `//`, `\\`), rute Admin, maupun rute Auth.
String sanitizeCustomerRedirect(String? raw) {
  if (raw == null) {
    return AppRoutes.home;
  }

  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      !trimmed.startsWith('/') ||
      trimmed.startsWith('//') ||
      trimmed.contains(r'\') ||
      trimmed.contains('?') ||
      trimmed.contains('#')) {
    return AppRoutes.home;
  }

  if (_allowedCustomerRedirects.contains(trimmed) ||
      _productDetailRedirectRegex.hasMatch(trimmed)) {
    return trimmed;
  }

  return AppRoutes.home;
}
