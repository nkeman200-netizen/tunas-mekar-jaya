import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_cubit.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_snap_page.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_status_page.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';

import '../fixtures/payment_fixtures.dart';

class _MockPaymentRepository extends Mock implements PaymentRepository {}

class _MockHealthRepository extends Mock implements HealthRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

class _MockHelpRepository extends Mock implements HelpRepository {}

class _MockUrlLauncherService extends Mock implements UrlLauncherService {}

class _MockAdminCatalogRepository extends Mock
    implements AdminCatalogRepository {}

class _MockProductImagePickerService extends Mock
    implements ProductImagePickerService {}

class _FakeTokenStorage implements TokenStorage {
  _FakeTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;
  int _epoch = 0;

  @override
  int get sessionEpoch => _epoch;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _epoch++;
    accessToken = tokens.accessToken;
    refreshToken = tokens.refreshToken;
  }

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (_epoch != expectedEpoch) return false;
    accessToken = tokens.accessToken;
    refreshToken = tokens.refreshToken;
    return true;
  }

  @override
  Future<void> clearTokens() async {
    _epoch++;
    accessToken = null;
    refreshToken = null;
  }
}

void main() {
  late _MockPaymentRepository paymentRepo;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    paymentRepo = _MockPaymentRepository();
  });

  test('PaymentSnapPage security validator guards initial URI & navigation decisions', () {
    expect(
      PaymentSnapPage.isAllowedInitialSnapUri(
        Uri.parse('https://app.sandbox.midtrans.com/snap/v2/vtweb/tok-123'),
      ),
      isTrue,
    );
    expect(
      PaymentSnapPage.isAllowedInitialSnapUri(
        Uri.parse('http://app.sandbox.midtrans.com/snap/v2/vtweb/tok-123'),
      ),
      isFalse,
    );
    expect(
      PaymentSnapPage.isAllowedInitialSnapUri(
        Uri.parse('https://evil.example.com/phish'),
      ),
      isFalse,
    );

    expect(
      PaymentSnapPage.classifyNavigationUrl(
        'https://tunasmekarjaya.local/finish?order_id=TMJ-1&status_code=200&transaction_status=settlement',
      ),
      SnapNavigationAction.finishCallback,
    );
    expect(
      PaymentSnapPage.classifyNavigationUrl('gojek://gopay/merchanttransfer?id=1'),
      SnapNavigationAction.externalAppDeepLink,
    );
    expect(
      PaymentSnapPage.classifyNavigationUrl('https://acs.bank-simulator.example/3ds'),
      SnapNavigationAction.allowInWebView,
    );
    expect(
      PaymentSnapPage.classifyNavigationUrl('javascript:alert(1)'),
      SnapNavigationAction.blockUnsafe,
    );
    expect(
      PaymentSnapPage.extractIntentFallbackUrl(
        'intent://pay#Intent;S.browser_fallback_url=https%3A%2F%2Fapp.sandbox.midtrans.com%2Fsnap;end',
      )?.toString(),
      'https://app.sandbox.midtrans.com/snap',
    );
    expect(
      PaymentSnapPage.extractIntentFallbackUrl(
        'intent://pay#Intent;S.browser_fallback_url=%ZZbad;end',
      ),
      isNull,
    );
    expect(
      PaymentSnapPage.extractIntentFallbackUrl(
        'intent://pay#Intent;S.browser_fallback_url=http%3A%2F%2Finsecure.example;end',
      ),
      isNull,
    );
  });

  testWidgets('PaymentStatusPage renders Waiting, Success, Failed Ubah Metode, and Late Refund states', (tester) async {
    final waiting = OrderModel.fromJson(PaymentFixtures.waitingOrderJson);
    final paid = OrderModel.fromJson(PaymentFixtures.paidOrderJson);
    final failed = OrderModel.fromJson(PaymentFixtures.failedRetryableOrderJson);
    final lateRefund =
        OrderModel.fromJson(PaymentFixtures.latePaymentRefundPendingJson);

    when(() => paymentRepo.syncPaymentStatus(42)).thenAnswer(
      (_) async => ApiSuccess(PaymentSyncResult(order: paid, gatewaySynced: true)),
    );

    final cubit = PaymentStatusCubit(
      orderId: 42,
      repository: paymentRepo,
      clock: () => DateTime.utc(2026, 12, 7, 2, 0, 0),
    );
    await cubit.initialize(initialOrder: waiting, autoOpenSnap: false);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: cubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Menunggu Pembayaran'), findsWidgets);
    expect(find.text('60:00'), findsOneWidget);
    expect(find.byKey(const Key('payment_pay_now_btn')), findsOneWidget);
    expect(find.byKey(const Key('payment_sync_btn')), findsOneWidget);

    // Sync -> Pembayaran Berhasil
    await tester.tap(find.byKey(const Key('payment_sync_btn')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Pembayaran Berhasil'), findsWidgets);
    expect(find.byKey(const Key('payment_success_orders_btn')), findsOneWidget);
    await cubit.close();

    // Failed retryable -> Ubah Metode Pembayaran
    final failedCubit = PaymentStatusCubit(
      orderId: 42,
      repository: paymentRepo,
      clock: () => DateTime.utc(2026, 12, 7, 2, 10, 0),
    );
    await failedCubit.initialize(initialOrder: failed, autoOpenSnap: false);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: failedCubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pembayaran Ditolak'), findsOneWidget);
    expect(find.byKey(const Key('payment_change_method_btn')), findsOneWidget);
    await failedCubit.close();

    // Late payment after expiry -> Menunggu Refund
    final refundCubit = PaymentStatusCubit(
      orderId: 42,
      repository: paymentRepo,
      clock: () => DateTime.utc(2026, 12, 7, 3, 1, 0),
    );
    await refundCubit.initialize(initialOrder: lateRefund, autoOpenSnap: false);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<PaymentStatusCubit>.value(
          value: refundCubit,
          child: PaymentStatusPage(
            onOpenSnap: (orderId, url) async => true,
            onViewOrders: () {},
            onBackHome: () {},
            onExplore: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pesanan Sudah Kedaluwarsa'), findsOneWidget);
    expect(find.text('Status Refund: Menunggu Refund'), findsOneWidget);
    await refundCubit.close();
  });

  testWidgets('AppRouter redirects Guest accessing /orders/42/payment to login & blocks Staff to /admin', (tester) async {
    final tokenStorage = _FakeTokenStorage();
    final authRepo = _MockAuthRepository();

    await tester.pumpWidget(
      TunasMekarJayaApp(
        healthRepository: _MockHealthRepository(),
        authRepository: authRepo,
        profileRepository: _MockProfileRepository(),
        addressRepository: _MockAddressRepository(),
        helpRepository: _MockHelpRepository(),
        urlLauncherService: _MockUrlLauncherService(),
        adminCatalogRepository: _MockAdminCatalogRepository(),
        productImagePickerService: _MockProductImagePickerService(),
        paymentRepository: paymentRepo,
        tokenStorage: tokenStorage,
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.orderPaymentPath(42),
      ),
    );
    await tester.pumpAndSettle();

    // Guest harus diarahkan ke halaman login
    expect(find.text('Masuk ke Akun'), findsOneWidget);

    // Non-customer (Staff) harus diarahkan ke /admin
    final staffStorage = _FakeTokenStorage(
      accessToken: 'staff-access',
      refreshToken: 'staff-refresh',
    );
    when(() => authRepo.fetchCurrentUser()).thenAnswer(
      (_) async => const ApiSuccess(
        AuthUser(
          id: 2,
          name: 'Staff',
          email: 'staff@example.com',
          role: AuthUserRole.staff,
          isActive: true,
          createdAt: '2026-12-01T00:00:00Z',
        ),
      ),
    );

    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('staff_app'),
        healthRepository: _MockHealthRepository(),
        authRepository: authRepo,
        profileRepository: _MockProfileRepository(),
        addressRepository: _MockAddressRepository(),
        helpRepository: _MockHelpRepository(),
        urlLauncherService: _MockUrlLauncherService(),
        adminCatalogRepository: _MockAdminCatalogRepository(),
        productImagePickerService: _MockProductImagePickerService(),
        paymentRepository: paymentRepo,
        tokenStorage: staffStorage,
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.orderPaymentPath(42),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Dashboard'), findsWidgets);
  });
}
