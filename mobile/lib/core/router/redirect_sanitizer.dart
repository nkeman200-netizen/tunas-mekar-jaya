import 'package:tunas_mekar_jaya/core/router/app_routes.dart';

const Set<String> _allowedCustomerRedirects = {
  AppRoutes.home,
  AppRoutes.explore,
  AppRoutes.favorites,
  AppRoutes.orders,
  AppRoutes.account,
  AppRoutes.accountEditProfile,
  AppRoutes.accountAddresses,
  AppRoutes.accountAddressesNew,
  AppRoutes.accountChangePassword,
  AppRoutes.help,
  AppRoutes.cart,
  AppRoutes.notifications,
};

final RegExp _addressEditPathPattern = RegExp(r'^/account/addresses/[1-9]\d*/edit$');
final RegExp _productDetailRedirectRegex = RegExp(r'^/products/[a-zA-Z0-9_-]+$');
final RegExp _productReviewsRedirectRegex =
    RegExp(r'^/products/[a-zA-Z0-9_-]+/reviews$');
final RegExp _orderDetailPathPattern = RegExp(r'^/orders/[1-9]\d{0,17}$');
final RegExp _orderPaymentPathPattern = RegExp(r'^/orders/[1-9]\d{0,17}/payment$');
final RegExp _orderWriteReviewPathPattern =
    RegExp(r'^/orders/[1-9]\d{0,17}/items/[1-9]\d{0,17}/review$');

/// Membersihkan parameter `?redirect=...` dengan whitelist eksak Etalase Customer (2A & Opsi A #9).
/// Menolak open-redirect (`https://`, `//`, `\\`), ID non-positif, rute Admin, maupun rute Auth.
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
      _addressEditPathPattern.hasMatch(trimmed) ||
      _productDetailRedirectRegex.hasMatch(trimmed) ||
      _productReviewsRedirectRegex.hasMatch(trimmed) ||
      _orderDetailPathPattern.hasMatch(trimmed) ||
      _orderPaymentPathPattern.hasMatch(trimmed) ||
      _orderWriteReviewPathPattern.hasMatch(trimmed)) {
    return trimmed;
  }

  return AppRoutes.home;
}
