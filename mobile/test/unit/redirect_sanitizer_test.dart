import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';

void main() {
  group('sanitizeCustomerRedirect (2A Open-Redirect & RBAC Whitelist)', () {
    test('meloloskan seluruh rute whitelist Etalase Customer yang sah', () {
      const allowed = [
        AppRoutes.home,
        AppRoutes.favorites,
        AppRoutes.orders,
        AppRoutes.account,
        AppRoutes.cart,
        AppRoutes.notifications,
      ];

      for (final route in allowed) {
        expect(sanitizeCustomerRedirect(route), equals(route));
      }
      expect(sanitizeCustomerRedirect('  /cart  '), equals(AppRoutes.cart));
    });

    test('menolak null, string kosong, dan path tanpa prefix slash ke /home', () {
      expect(sanitizeCustomerRedirect(null), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(''), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('   '), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('cart'), equals(AppRoutes.home));
    });

    test('menolak rute Admin & Owner agar tidak dapat dibajak lewat query redirect', () {
      expect(sanitizeCustomerRedirect(AppRoutes.admin), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.adminCatalog), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.adminOwnerStaff), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.adminOwnerReports), equals(AppRoutes.home));
    });

    test('menolak rute Auth & Diagnostik agar tidak memicu loop redirect', () {
      expect(sanitizeCustomerRedirect(AppRoutes.splash), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.login), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.register), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.forgotPassword), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.resetPassword), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(AppRoutes.diagnosticsHealth), equals(AppRoutes.home));
    });

    test('menolak URL eksternal, scheme-relative //, backslash, dan query bertumpuk', () {
      expect(sanitizeCustomerRedirect('https://evil.com'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('http://evil.com/cart'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('//evil.com'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('///home'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect(r'\\evil.com'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('/cart?next=https://evil.com'), equals(AppRoutes.home));
      expect(sanitizeCustomerRedirect('/unknown-page'), equals(AppRoutes.home));
    });

    test('helper URI AppRoutes mensanitasi target & membuang payload berbahaya', () {
      expect(
        AppRoutes.loginWithRedirect('https://evil.com'),
        equals('/login?redirect=%2Fhome'),
      );
      expect(
        AppRoutes.registerWithRedirect(AppRoutes.adminOwnerStaff),
        equals('/register?redirect=%2Fhome'),
      );
      expect(
        AppRoutes.loginWithRedirect(AppRoutes.cart),
        equals('/login?redirect=%2Fcart'),
      );
      expect(AppRoutes.splashWithRedirect(AppRoutes.home), equals('/splash'));
      expect(
        AppRoutes.splashWithRedirect(AppRoutes.cart),
        equals('/splash?redirect=%2Fcart'),
      );
      expect(
        AppRoutes.splashWithRedirect(AppRoutes.admin),
        equals('/splash'),
      );
    });

    test('meloloskan rute dinamis productReviews dan customerWriteReview yang sah dan menolak ID tidak valid', () {
      expect(
        sanitizeCustomerRedirect(AppRoutes.productReviewsPath('monstera-deliciosa')),
        equals('/products/monstera-deliciosa/reviews'),
      );
      expect(
        sanitizeCustomerRedirect(AppRoutes.customerWriteReviewPath(50, 501)),
        equals('/orders/50/items/501/review'),
      );
      expect(
        sanitizeCustomerRedirect('/orders/0/items/501/review'),
        equals(AppRoutes.home),
      );
      expect(
        sanitizeCustomerRedirect('/orders/50/items/abc/review'),
        equals(AppRoutes.home),
      );
      expect(
        sanitizeCustomerRedirect('/products/monstera/reviews/extra'),
        equals(AppRoutes.home),
      );
    });
  });
}
