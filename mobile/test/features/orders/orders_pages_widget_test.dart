import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/guest_prompt_view.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_orders_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_orders_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/owner_cancellations_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';

import '../../fixtures/auth_responses.dart';
import '../../fixtures/orders_fixtures.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockHealthRepository extends Mock implements HealthRepository {}

class _FakeTokenStorage implements TokenStorage {
  _FakeTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;
  final int _epoch = 0;

  @override
  int get sessionEpoch => _epoch;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {}

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async =>
      true;

  @override
  Future<void> clearTokens() async {
    accessToken = null;
    refreshToken = null;
  }
}

void main() {
  late _MockOrdersRepository repo;

  setUpAll(() {
    registerFallbackValue(CustomerOrderTab.all);
    registerFallbackValue(AdminOrderTab.all);
    registerFallbackValue(OwnerCancellationTab.pending);
  });

  setUp(() {
    repo = _MockOrdersRepository();
  });

  testWidgets('CustomerOrdersPage menampilkan 5 tab + Semua, Empty state, dan memicu Beli Lagi', (tester) async {
    when(
      () => repo.fetchCustomerOrders(
        tab: CustomerOrderTab.all,
        page: 1,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.completedOrderJson)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(
      () => repo.fetchCustomerOrders(
        tab: CustomerOrderTab.unpaid,
        page: 1,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        PaginatedOrdersResult(
          items: [],
          page: 1,
          perPage: 20,
          total: 0,
          totalPages: 0,
        ),
      ),
    );
    when(() => repo.buyAgain(45)).thenAnswer(
      (_) async => ApiSuccess(
        BuyAgainResultModel.fromJson(OrdersFixtures.buyAgainPartialResultJson),
      ),
    );

    BuyAgainResult? synced;
    final cubit = CustomerOrdersCubit(repo)..loadOrders();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BlocProvider<CustomerOrdersCubit>.value(
            value: cubit,
            child: CustomerOrdersPage(
              onOpenDetail: (_) {},
              onPayOrder: (_) {},
              onExploreCatalog: () {},
              onBuyAgainSuccess: (r) => synced = r,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Belum Bayar'), findsOneWidget);
    expect(find.text('Diproses'), findsOneWidget);
    expect(find.text('Dikirim / Siap Diambil'), findsOneWidget);
    expect(find.text('Selesai'), findsWidgets);
    expect(find.text('TMJ-20261207-DONE0045'), findsOneWidget);

    await tester.tap(find.text('Beli Lagi'));
    await tester.pumpAndSettle();
    expect(synced, isNotNull);
    expect(synced!.skippedItems, hasLength(1));

    await tester.tap(find.text('Belum Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Filter'), findsOneWidget);

    when(
      () => repo.fetchCustomerOrders(
        tab: CustomerOrderTab.all,
        page: 1,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        PaginatedOrdersResult(
          items: [],
          page: 1,
          perPage: 20,
          total: 0,
          totalPages: 0,
        ),
      ),
    );
    await tester.tap(find.text('Reset Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Jelajahi Katalog'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('CustomerOrderDetailPage konfirmasi Pesanan Diterima via dialog', (tester) async {
    when(() => repo.fetchCustomerOrderDetail(44)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson),
      ),
    );
    when(() => repo.confirmReceived(44)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.completedOrderJson),
      ),
    );

    final cubit = CustomerOrderDetailCubit(orderId: 44, repository: repo)
      ..loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<CustomerOrderDetailCubit>.value(
          value: cubit,
          child: CustomerOrderDetailPage(
            onBack: () {},
            onPayOrder: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JP-99887766'), findsOneWidget);
    await tester.ensureVisible(find.text('Pesanan Diterima'));
    await tester.tap(find.text('Pesanan Diterima'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ya, Sudah Diterima'));
    await tester.pumpAndSettle();

    verify(() => repo.confirmReceived(44)).called(1);
    expect(cubit.state.order?.status, 'completed');
    await cubit.close();
  });

  testWidgets('AdminOrderDetailPage menolak resi spasi-saja di ShipOrderDialog & mengirim resi trimmed', (tester) async {
    when(() => repo.fetchAdminOrderDetail(47)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
      ),
    );
    when(
      () => repo.fetchAdminOrders(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [
            OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
          ],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(
      () => repo.updateAdminOrderStatus(
        orderId: 47,
        status: 'shipped',
        trackingNumber: 'JNE-009911',
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson({
          ...OrdersFixtures.shippedExpeditionOrderJson,
          'id': 47,
          'tracking_number': 'JNE-009911',
        }),
      ),
    );

    final cubit = AdminOrderDetailCubit(orderId: 47, repository: repo)
      ..loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<AdminOrderDetailCubit>.value(
          value: cubit,
          child: AdminOrderDetailPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Kirim & Input Resi'));
    await tester.tap(find.text('Kirim & Input Resi'));
    await tester.pumpAndSettle();

    // Uji spasi-saja, <3 char, dan karakter terlarang ditolak validasi lokal
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Simpan & Kirim'));
    await tester.pump();
    expect(find.textContaining('wajib diisi'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'AB');
    await tester.tap(find.text('Simpan & Kirim'));
    await tester.pump();
    expect(find.textContaining('3 sampai 100 karakter'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'RESI@!#');
    await tester.tap(find.text('Simpan & Kirim'));
    await tester.pump();
    expect(find.textContaining('hanya boleh berisi'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  JNE-009911  ');
    await tester.tap(find.text('Simpan & Kirim'));
    await tester.pumpAndSettle();

    verify(
      () => repo.updateAdminOrderStatus(
        orderId: 47,
        status: 'shipped',
        trackingNumber: 'JNE-009911',
      ),
    ).called(1);
    expect(cubit.state.order?.trackingNumber, 'JNE-009911');
    await cubit.close();
  });

  testWidgets('AdminOrdersPage menampilkan Error view + Coba Lagi & SnackBar error loadMore', (tester) async {
    var shouldFail = true;
    when(
      () => repo.fetchAdminOrders(
        tab: AdminOrderTab.all,
        page: 1,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer((_) async {
      if (shouldFail) {
        return const ApiError(
          ServerFailure(code: 'SERVER_ERROR', message: 'Gagal memuat pesanan'),
        );
      }
      return ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
          page: 1,
          perPage: 1,
          total: 2,
          totalPages: 2,
        ),
      );
    });
    when(
      () => repo.fetchAdminOrders(
        tab: AdminOrderTab.all,
        page: 2,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => const ApiError(
        ServerFailure(code: 'SERVER_ERROR', message: 'Gagal muat halaman berikutnya'),
      ),
    );

    final cubit = AdminOrdersCubit(repo, perPage: 1)..loadOrders();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<AdminOrdersCubit>.value(
          value: cubit,
          child: AdminOrdersPage(
            onBack: () {},
            onOpenDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
    shouldFail = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Ajuan Batal'), findsWidgets);
    expect(find.text('TMJ-20261207-CANC0046'), findsOneWidget);

    await cubit.loadMore();
    await tester.pump();
    expect(find.text('Gagal muat halaman berikutnya'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('AdminOrderDetailPage status cancel_requested merender banner read-only tanpa tombol ubah status', (tester) async {
    when(() => repo.fetchAdminOrderDetail(46)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson),
      ),
    );

    final cubit = AdminOrderDetailCubit(orderId: 46, repository: repo)
      ..loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<AdminOrderDetailCubit>.value(
          value: cubit,
          child: AdminOrderDetailPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('menunggu keputusan Owner'), findsOneWidget);
    expect(find.text('Kirim & Input Resi'), findsNothing);
    expect(find.text('Siap Diambil'), findsNothing);
    expect(find.text('Tandai Selesai'), findsNothing);
    await cubit.close();
  });

  testWidgets('CustomerOrdersPage menampilkan SnackBar saat 409 BUY_AGAIN_UNAVAILABLE', (tester) async {
    when(
      () => repo.fetchCustomerOrders(
        tab: CustomerOrderTab.all,
        page: 1,
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.completedOrderJson)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.buyAgain(45)).thenAnswer(
      (_) async => const ApiError(
        ServerFailure(
          code: 'BUY_AGAIN_UNAVAILABLE',
          message: 'Tidak ada produk dari pesanan ini yang tersedia.',
          statusCode: 409,
        ),
      ),
    );

    final cubit = CustomerOrdersCubit(repo)..loadOrders();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BlocProvider<CustomerOrdersCubit>.value(
            value: cubit,
            child: CustomerOrdersPage(
              onOpenDetail: (_) {},
              onPayOrder: (_) {},
              onExploreCatalog: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beli Lagi'));
    await tester.pump();
    expect(
      find.text('Tidak ada produk dari pesanan ini yang tersedia.'),
      findsOneWidget,
    );
    await cubit.close();
  });

  testWidgets('GoRouter RBAC: Guest melihat GuestPromptView di /orders, Customer akses /orders/44 & ditolak di /admin/orders/47, Staff akses /admin/orders/47', (tester) async {
    final authRepo = _MockAuthRepository();
    final healthRepo = _MockHealthRepository();
    final customerUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);
    final staffUser = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);

    when(
      () => repo.fetchCustomerOrders(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        PaginatedOrdersResult(
          items: [],
          page: 1,
          perPage: 20,
          total: 0,
          totalPages: 0,
        ),
      ),
    );
    when(() => repo.fetchCustomerOrderDetail(44)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.shippedExpeditionOrderJson),
      ),
    );
    when(() => repo.fetchAdminOrderDetail(47)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
      ),
    );
    when(
      () => repo.fetchAdminOrders(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [
            OrderModel.fromJson(OrdersFixtures.adminProcessingExpeditionJson),
          ],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );

    // 1. Guest tap tab Pesanan -> tetap GuestPromptView
    await tester.pumpWidget(
      TunasMekarJayaApp(
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.orders,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GuestPromptView), findsOneWidget);

    // 2. Customer ke /orders/44 sukses, lalu Customer ke /admin/orders/47 ditolak ke /home
    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(customerUser));
    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('cust_detail'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.customerOrderDetailPath(44),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CustomerOrderDetailPage), findsOneWidget);
    expect(find.text('JP-99887766'), findsOneWidget);

    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('cust_blocked_admin'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.adminOrderDetailPath(47),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CustomerShellPage), findsOneWidget);
    expect(find.byType(AdminOrderDetailPage), findsNothing);

    // 3. Staff membuka Pesanan Masuk dari AdminShellPage -> Detail Order 47, dan Staff ditolak dari /orders/44 ke /admin
    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(staffUser));
    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('staff_detail'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.admin,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan Masuk'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminOrdersPage), findsOneWidget);
    await tester.tap(find.text('TMJ-20261207-ADM0047'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminOrderDetailPage), findsOneWidget);
    expect(find.text('Kirim & Input Resi'), findsOneWidget);

    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('staff_blocked_cust'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.customerOrderDetailPath(44),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AdminShellPage), findsOneWidget);
    expect(find.byType(CustomerOrderDetailPage), findsNothing);

    // 4. Owner dapat mengakses AdminOrdersPage
    final ownerUser = AuthUserModel.fromJson(AuthResponseFixtures.ownerUserJson);
    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(ownerUser));
    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('owner_orders'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.admin,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan Masuk'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminOrdersPage), findsOneWidget);
  });

  testWidgets('CustomerOrderDetailPage: batal instan pending_payment & validasi alasan 5..255 runes pada processing', (tester) async {
    when(() => repo.fetchCustomerOrderDetail(42)).thenAnswer(
      (_) async => ApiSuccess(OrderModel.fromJson(OrdersFixtures.unpaidOrderJson)),
    );
    when(() => repo.cancelCustomerOrder(orderId: 42, reason: null)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.instantCancelledUnpaidOrderJson),
      ),
    );

    final cubit42 = CustomerOrderDetailCubit(orderId: 42, repository: repo)
      ..loadDetail();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<CustomerOrderDetailCubit>.value(
          value: cubit42,
          child: CustomerOrderDetailPage(onBack: () {}, onPayOrder: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Batalkan'));
    await tester.pumpAndSettle();
    expect(find.text('Batalkan Pesanan?'), findsOneWidget);

    await tester.tap(find.text('Ya, Batalkan'));
    await tester.pumpAndSettle();
    verify(() => repo.cancelCustomerOrder(orderId: 42, reason: null)).called(1);
    expect(cubit42.state.order?.status, 'cancelled');
    await cubit42.close();

    // Processing paid: wajib alasan >= 5 runes setelah normalisasi whitespace
    when(() => repo.fetchCustomerOrderDetail(43)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.processingPickupOrderJson),
      ),
    );
    when(
      () => repo.cancelCustomerOrder(
        orderId: 43,
        reason: 'Salah pilih ukuran pot',
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson({
          ...OrdersFixtures.cancelRequestedAdminOrderJson,
          'id': 43,
          'cancellation_reason': 'Salah pilih ukuran pot',
        }),
      ),
    );

    final cubit43 = CustomerOrderDetailCubit(orderId: 43, repository: repo)
      ..loadDetail();
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('detail_43'),
        theme: AppTheme.light,
        home: BlocProvider<CustomerOrderDetailCubit>.value(
          value: cubit43,
          child: CustomerOrderDetailPage(onBack: () {}, onPayOrder: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajukan Pembatalan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'a   b');
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pump();
    expect(find.textContaining('minimal 5 karakter'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Salah   pilih\nukuran  pot  ');
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();

    verify(
      () => repo.cancelCustomerOrder(
        orderId: 43,
        reason: 'Salah pilih ukuran pot',
      ),
    ).called(1);
    expect(cubit43.state.order?.status, 'cancel_requested');
    await cubit43.close();
  });

  testWidgets('GoRouter RBAC: Staff ditolak dari /admin/owner/cancellations ke /admin, Owner masuk OwnerCancellationsPage & bisa approve', (tester) async {
    final healthRepo = _MockHealthRepository();
    final authRepo = _MockAuthRepository();

    when(
      () => repo.fetchOwnerCancellations(
        tab: any(named: 'tab'),
        page: any(named: 'page'),
        perPage: any(named: 'perPage'),
        query: any(named: 'query'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.approveCancellation(46)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson),
      ),
    );

    // 1. Staff diblokir ke AdminShellPage
    final staffUser = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);
    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(staffUser));

    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('staff_blocked_owner_cancel'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.adminOwnerCancellations,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AdminShellPage), findsOneWidget);
    expect(find.byType(OwnerCancellationsPage), findsNothing);

    // 2. Owner mengakses Pusat Persetujuan Batal & Refund lalu approve
    final ownerUser = AuthUserModel.fromJson(AuthResponseFixtures.ownerUserJson);
    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(ownerUser));

    await tester.pumpWidget(
      TunasMekarJayaApp(
        key: const ValueKey('owner_cancellations_allowed'),
        healthRepository: healthRepo,
        authRepository: authRepo,
        ordersRepository: repo,
        tokenStorage: _FakeTokenStorage(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
        ),
        sessionExpiryNotifier: SessionExpiryNotifier(),
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.admin,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Persetujuan Batal & Refund'));
    await tester.tap(find.text('Persetujuan Batal & Refund'));
    await tester.pumpAndSettle();
    expect(find.byType(OwnerCancellationsPage), findsOneWidget);

    await tester.tap(find.text('Setujui & Pulihkan Stok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Setujui'));
    await tester.pumpAndSettle();
    verify(() => repo.approveCancellation(46)).called(1);
  });

  testWidgets('OwnerCancellationsPage mendukung Tolak Ajuan dan Tandai Refund Selesai via dialog konfirmasi', (tester) async {
    when(
      () => repo.fetchOwnerCancellations(
        tab: OwnerCancellationTab.pending,
        page: 1,
        perPage: 20,
        query: '',
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.cancelRequestedAdminOrderJson)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.rejectCancellation(46)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson(OrdersFixtures.rejectedProcessingOrderJson),
      ),
    );
    when(
      () => repo.fetchOwnerCancellations(
        tab: OwnerCancellationTab.approvedRefundPending,
        page: 1,
        perPage: 20,
        query: '',
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOrdersResult(
          items: [OrderModel.fromJson(OrdersFixtures.approvedRefundPendingOrderJson)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.markRefundCompleted(46)).thenAnswer(
      (_) async => ApiSuccess(
        OrderModel.fromJson({
          ...OrdersFixtures.refundCompletedOrderJson,
          'id': 46,
        }),
      ),
    );

    final cubit = OwnerCancellationsCubit(repo)..loadCancellations();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<OwnerCancellationsCubit>.value(
          value: cubit,
          child: OwnerCancellationsPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tolak Ajuan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Tolak'));
    await tester.pumpAndSettle();
    verify(() => repo.rejectCancellation(46)).called(1);

    await tester.tap(find.text('Menunggu Refund'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai Refund Selesai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Refund Selesai'));
    await tester.pumpAndSettle();
    verify(() => repo.markRefundCompleted(46)).called(1);
    await cubit.close();
  });
}
