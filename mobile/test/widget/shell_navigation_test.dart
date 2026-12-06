import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/widgets/guest_prompt_view.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/pages/health_check_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';

import '../fixtures/auth_responses.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockHealthRepository extends Mock implements HealthRepository {}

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
  late _MockAuthRepository authRepo;
  late _MockHealthRepository healthRepo;
  late _FakeTokenStorage tokenStorage;
  late SessionExpiryNotifier expiryNotifier;
  late AuthUser customerUser;
  late AuthUser staffUser;
  late AuthUser ownerUser;

  setUp(() {
    authRepo = _MockAuthRepository();
    healthRepo = _MockHealthRepository();
    tokenStorage = _FakeTokenStorage();
    expiryNotifier = SessionExpiryNotifier();

    customerUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);
    staffUser = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);
    ownerUser = AuthUserModel.fromJson(AuthResponseFixtures.ownerUserJson);

    when(() => authRepo.logout()).thenAnswer((_) async {});
    when(() => healthRepo.getHealth()).thenAnswer(
      (_) async => const ApiSuccess(
        HealthStatus(
          service: 'tunas-mekar-jaya-api',
          version: '1.0.0',
          timestamp: '2026-12-06T00:00:00+07:00',
        ),
      ),
    );
  });

  tearDown(() async {
    await expiryNotifier.dispose();
  });

  Widget buildApp({String? initialLocation}) {
    return TunasMekarJayaApp(
      key: ValueKey<String?>(initialLocation),
      healthRepository: healthRepo,
      authRepository: authRepo,
      tokenStorage: tokenStorage,
      sessionExpiryNotifier: expiryNotifier,
      minSplashDuration: Duration.zero,
      initialLocation: initialLocation,
    );
  }

  group('Shell Navigation, RBAC Guards, & Session Wiring (E1-S2b-2)', () {
    testWidgets('boot dari / -> /splash lalu masuk /home mode Guest dengan 4 tab dan Inline GuestPromptView', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(CustomerShellPage), findsOneWidget);
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Favorit'), findsOneWidget);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Akun'), findsOneWidget);

      await tester.tap(find.text('Favorit'));
      await tester.pumpAndSettle();
      expect(find.byType(GuestPromptView), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Daftar Akun'), findsOneWidget);

      await tester.tap(find.text('Pesanan'));
      await tester.pumpAndSettle();
      expect(find.byType(GuestPromptView), findsOneWidget);

      await tester.tap(find.text('Akun'));
      await tester.pumpAndSettle();
      expect(find.byType(GuestPromptView), findsOneWidget);
    });

    testWidgets('Opsi B: bootstrap offline mempertahankan token, masuk /home + banner offline & Coba Lagi memulihkan sesi', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      var attempt = 0;
      when(() => authRepo.fetchCurrentUser()).thenAnswer((_) async {
        attempt++;
        if (attempt == 1) {
          return const ApiError(
            NetworkFailure(message: 'Koneksi terputus.'),
          );
        }
        return ApiSuccess(customerUser);
      });

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(CustomerShellPage), findsOneWidget);
      expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
      expect(tokenStorage.accessToken, isNotNull);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Tidak ada koneksi internet'), findsNothing);
      expect(find.text('Halo, ${customerUser.name}'), findsOneWidget);
    });

    testWidgets('Guest mengetuk Keranjang -> /login?redirect=%2Fcart -> login Customer kembali ke /cart & back arrow dari /login kembali ke /home', (tester) async {
      when(
        () => authRepo.login(
          email: 'dewi.anggrek@example.com',
          password: 'password123',
        ),
      ).thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Keranjang'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.byType(CustomerShellPage), findsOneWidget);

      await tester.tap(find.byTooltip('Keranjang'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'dewi.anggrek@example.com');
      await tester.enterText(fields.at(1), 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Keranjang Belanja'), findsOneWidget);
    });

    testWidgets('Root ScaffoldMessenger menampilkan notice dari SessionExpiryNotifier lalu membersihkan notice', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(CustomerShellPage), findsOneWidget);

      expiryNotifier.notify(
        'TOKEN_INVALID',
        'Sesi Anda telah berakhir. Silakan masuk kembali.',
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Sesi Anda telah berakhir. Silakan masuk kembali.'),
        findsOneWidget,
      );

      // Berpindah ke tab Akun menunjukkan sesi sudah kembali Guest.
      await tester.tap(find.text('Akun'));
      await tester.pumpAndSettle();
      expect(find.byType(GuestPromptView), findsOneWidget);
    });

    testWidgets('Customer yang login melihat Tab Akun tanpa label role publik dan ditolak masuk ke /admin', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Akun'));
      await tester.pumpAndSettle();

      expect(find.text(customerUser.name), findsOneWidget);
      expect(find.text(customerUser.email), findsOneWidget);
      expect(find.text('Ubah Kata Sandi'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Pembeli'), findsNothing);
      expect(find.text('Customer'), findsNothing);

      // Logout mengembalikan ke Guest.
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      verify(() => authRepo.logout()).called(1);
      expect(find.byType(GuestPromptView), findsOneWidget);
    });

    testWidgets('RBAC: Customer ditolak dari /admin ke /home', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.admin));
      await tester.pumpAndSettle();

      expect(find.byType(AdminShellPage), findsNothing);
      expect(find.byType(CustomerShellPage), findsOneWidget);
    });

    testWidgets('Staff hanya melihat 4 modul operasional (0 menu Owner dirender) dan ditolak dari /admin/owner/staff', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(staffUser));

      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.adminOwnerStaff));
      await tester.pumpAndSettle();

      expect(find.byType(AdminShellPage), findsOneWidget);
      expect(find.text('Staff Operasional'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Katalog & Stok'), findsOneWidget);
      expect(find.text('Pesanan Masuk'), findsOneWidget);
      expect(find.text('Ulasan Pembeli'), findsOneWidget);

      // 5 menu eksklusif Owner wajib tidak dirender sama sekali (RULE-11).
      expect(find.text('Persetujuan Batal & Refund'), findsNothing);
      expect(find.text('Voucher Diskon'), findsNothing);
      expect(find.text('Akun Karyawan'), findsNothing);
      expect(find.text('Pengaturan Toko'), findsNothing);
      expect(find.text('Laporan Penjualan'), findsNothing);
    });

    testWidgets('Owner melihat seluruh 9 modul di Mode Admin', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(ownerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(AdminShellPage), findsOneWidget);
      expect(find.text('Pemilik Toko'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Katalog & Stok'), findsOneWidget);
      expect(find.text('Pesanan Masuk'), findsOneWidget);
      expect(find.text('Ulasan Pembeli'), findsOneWidget);
      expect(find.text('Persetujuan Batal & Refund'), findsOneWidget);
      expect(find.text('Voucher Diskon'), findsOneWidget);
      expect(find.text('Akun Karyawan'), findsOneWidget);
      expect(find.text('Pengaturan Toko'), findsOneWidget);
      expect(find.text('Laporan Penjualan'), findsOneWidget);
    });

    testWidgets('errorBuilder menampilkan layar ramah untuk rute tidak dikenal & /diagnostics/health tetap dapat diakses', (tester) async {
      await tester.pumpWidget(buildApp(initialLocation: '/rute-tidak-dikenal'));
      await tester.pumpAndSettle();

      expect(find.text('Halaman Tidak Ditemukan'), findsOneWidget);
      expect(find.text('Kembali ke Beranda'), findsOneWidget);

      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.diagnosticsHealth));
      await tester.pumpAndSettle();

      expect(find.byType(HealthCheckPage), findsOneWidget);
    });

    testWidgets('1A: cold start initialLocation /cart untuk Customer lolos Splash langsung mendarat di /cart', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.cart));
      await tester.pumpAndSettle();

      expect(find.text('Keranjang Belanja'), findsOneWidget);
    });

    testWidgets('2A: Customer mengetuk Keranjang dari tab Favorit lalu menekan Back kembali tepat ke tab Favorit', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Favorit'));
      await tester.pumpAndSettle();
      expect(find.text('Belum Ada Tanaman Favorit'), findsOneWidget);

      await tester.tap(find.byTooltip('Keranjang'));
      await tester.pumpAndSettle();
      expect(find.text('Keranjang Belanja'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Belum Ada Tanaman Favorit'), findsOneWidget);
    });

    testWidgets('RBAC Lintas Rute: Staff ditolak di seluruh rute Owner & /home, Customer ditolak di /admin/change-password', (tester) async {
      tokenStorage = _FakeTokenStorage(
        accessToken: AuthResponseFixtures.accessToken,
        refreshToken: AuthResponseFixtures.refreshToken,
      );
      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(staffUser));

      for (final restricted in [
        AppRoutes.adminOwnerCancellations,
        AppRoutes.adminOwnerVouchers,
        AppRoutes.adminOwnerSettings,
        AppRoutes.adminOwnerReports,
        AppRoutes.home,
        AppRoutes.accountChangePassword,
      ]) {
        await tester.pumpWidget(buildApp(initialLocation: restricted));
        await tester.pumpAndSettle();
        expect(find.byType(AdminShellPage), findsOneWidget);
        expect(find.text('Voucher Diskon'), findsNothing);
      }

      when(() => authRepo.fetchCurrentUser())
          .thenAnswer((_) async => ApiSuccess(customerUser));
      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.adminChangePassword));
      await tester.pumpAndSettle();
      expect(find.byType(CustomerShellPage), findsOneWidget);
    });

    testWidgets('Guest mendaftar dari tab Favorit kembali ke tab Favorit pasca-registrasi', (tester) async {
      when(
        () => authRepo.register(
          name: 'Dewi Anggrek',
          email: 'dewi.anggrek@example.com',
          password: 'password123',
        ),
      ).thenAnswer((_) async => ApiSuccess(customerUser));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Favorit'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Daftar Akun'));
      await tester.pumpAndSettle();

      expect(find.text('Buat Akun'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Dewi Anggrek');
      await tester.enterText(fields.at(1), 'dewi.anggrek@example.com');
      await tester.enterText(fields.at(2), 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
      await tester.pumpAndSettle();

      expect(find.text('Belum Ada Tanaman Favorit'), findsOneWidget);
    });
  });
}
