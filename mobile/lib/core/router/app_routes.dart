import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';

/// Konstanta rute kanonik seluruh aplikasi (Customer Etalase, Auth, Diagnostik, & Mode Admin).
class AppRoutes {
  const AppRoutes._();

  static const String root = '/';
  static const String splash = '/splash';

  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';

  static const String home = '/home';
  static const String explore = '/explore';
  static const String productDetail = '/products/:idOrSlug';
  static const String productReviews = '/products/:idOrSlug/reviews';
  static const String favorites = '/favorites';

  static String productDetailPath(String idOrSlug) => '/products/$idOrSlug';
  static String productReviewsPath(String idOrSlug) =>
      '/products/$idOrSlug/reviews';
  static String exploreCategoryPath(int categoryId) =>
      '$explore?category_id=$categoryId';
  static const String orders = '/orders';
  static const String customerOrderDetail = '/orders/:id';
  static const String customerWriteReview =
      '/orders/:orderId/items/:itemId/review';
  static String customerOrderDetailPath(int id) => '/orders/$id';
  static String customerWriteReviewPath(int orderId, int itemId) =>
      '/orders/$orderId/items/$itemId/review';
  static const String account = '/account';
  static const String accountEditProfile = '/account/edit-profile';
  static const String accountAddresses = '/account/addresses';
  static const String accountAddressesNew = '/account/addresses/new';
  static const String accountAddressEdit = '/account/addresses/:id/edit';
  static const String accountChangePassword = '/account/change-password';

  static const String help = '/help';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderCreated = '/checkout/success';
  static const String orderPayment = '/orders/:id/payment';
  static String orderPaymentPath(int id) => '/orders/$id/payment';
  static const String notifications = '/notifications';
  static const String diagnosticsHealth = '/diagnostics/health';

  static String accountAddressEditPath(int id) => '/account/addresses/$id/edit';

  static const String admin = '/admin';
  static const String adminCatalog = '/admin/catalog';
  static const String adminCatalogCategories = '/admin/catalog/categories';
  static const String adminCatalogNew = '/admin/catalog/new';
  static const String adminCatalogEdit = '/admin/catalog/:id/edit';
  static const String adminOrders = '/admin/orders';
  static const String adminOrderDetail = '/admin/orders/:id';
  static String adminOrderDetailPath(int id) => '/admin/orders/$id';

  static String adminCatalogEditPath(int id) => '/admin/catalog/$id/edit';
  static const String adminReviews = '/admin/reviews';
  static const String adminChangePassword = '/admin/change-password';

  static const String adminOwnerPrefix = '/admin/owner/';
  static const String adminOwnerCancellations = '/admin/owner/cancellations';
  static const String adminOwnerVouchers = '/admin/owner/vouchers';
  static const String adminOwnerStaff = '/admin/owner/staff';
  static const String adminOwnerSettings = '/admin/owner/settings';
  static const String adminOwnerReports = '/admin/owner/reports';

  /// Membangun URI `/login?redirect=...` dengan sanitasi whitelist Customer (`2A`).
  static String loginWithRedirect(String? redirectPath) {
    if (redirectPath == null || redirectPath.trim().isEmpty) {
      return login;
    }
    final safe = sanitizeCustomerRedirect(redirectPath);
    return '$login?redirect=${Uri.encodeQueryComponent(safe)}';
  }

  /// Membangun URI `/register?redirect=...` dengan sanitasi whitelist Customer (`2A`).
  static String registerWithRedirect(String? redirectPath) {
    if (redirectPath == null || redirectPath.trim().isEmpty) {
      return register;
    }
    final safe = sanitizeCustomerRedirect(redirectPath);
    return '$register?redirect=${Uri.encodeQueryComponent(safe)}';
  }

  /// Membangun URI `/splash?redirect=...` untuk target whitelist Customer saat cold start (`1A`).
  static String splashWithRedirect(String? redirectPath) {
    if (redirectPath == null || redirectPath.trim().isEmpty) {
      return splash;
    }
    final safe = sanitizeCustomerRedirect(redirectPath);
    if (safe == home) {
      return splash;
    }
    return '$splash?redirect=${Uri.encodeQueryComponent(safe)}';
  }
}
