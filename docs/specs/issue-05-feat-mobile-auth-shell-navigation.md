# [TECH SPEC] [FEAT] Issue #5: Mobile Flutter Auth Flow, Secure Storage, Dio Single-Flight Auto-Refresh, & Shell Navigasi 4 Tab vs Mode Admin (E1-S2b)

- **Target GitHub Issue:** [#5](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/5)
- **Branch & Strategi Pengiriman (`B2`):** Dipecah menjadi **2 Sub-PR Berurutan** (~25–30 berkas/PR agar review tim ringan):
  - **Sub-PR 1 (`E1-S2b-1`):** `feature/issue-5-mobile-auth-core-pages` *(Core Auth Engine, Secure Storage, AuthInterceptor, Theme, & 6 Layar Auth — menautkan `Part of #5`)*
  - **Sub-PR 2 (`E1-S2b-2`):** `feature/issue-5-mobile-auth-shell-navigation` *(Shell 4 Tab Etalase, Mode Admin Staff/Owner, GoRouter Guard, Golden Tests, & E2E Mailtrap — menautkan `Closes #5`)*
- **Traceability (`PRD.md`):** `[Covers: FR-1, FR-2, FR-3, FR-4, RULE-10, RULE-11, RULE-15, DEC-6, DEC-9, DEC-10]`
- **Prasasti Epik:** `docs/epics/e1-s2-auth-navigation.md` (`E1-S2b` — Fase 2 dari 2, *Depends: `E1-S2a` #3 / PR #4*)
- **Konsensus Terkait:** `[ADR-2026-12-03]` (`.agents/rules/ARCHITECTURE.md`) + Konsensus `/feature-spec` (`Pengalaman A`) + Konsensus `/design-review #5` (`1A`, `2A`, `3A`, `4A`) + Revisi Adversarial Plan Review (`A2`, `B2`, & 8 *Batch Fixes*) + Penyelarasan `/prototype` (**Opsi B:** *Splash Otomatis Tanpa Layar Offline Penahan + Banner Offline Inline di Shell*, tombol `←` tunggal kiri atas, nol diksi role publik, **Register 3 field tanpa No WA** dialihkan ke Buku Alamat `E1-S3`, & **auto-pindah Lupa Sandi ➔ Reset OTP + Countdown 10 mnt / Cooldown 60 dtk**)
- **Status Tech Spec:** **Final & Selaras Kanvas Penpot v2** *(Lulus Adversarial Plan Review 3-Lensa + Penyelarasan `/prototype`)*
- **Arsip Permanen:** `docs/specs/issue-05-feat-mobile-auth-shell-navigation.md`

---

## 1. Ringkasan Tujuan & Batas Ruang Lingkup
Membangun fondasi autentikasi mobile, penyimpanan token terenkripsi, *auto-refresh* aman *single-flight*, dan shell navigasi adaptif **Flutter (Dart)** untuk **Tunas Mekar Jaya** yang terhubung 100% ke 8 endpoint `/api/v1/auth/*` ([docs/api/openapi.json](../../docs/api/openapi.json)):
1. **Keamanan Token & HTTP Core (`mobile/lib/core/`):**
   - `TokenStorage` (`flutter_secure_storage` dengan `android:allowBackup="false"`, *self-healing* `PlatformException` di `read`/`saveTokens`/`clearTokens`, `AndroidOptions`/`IOSOptions`, serta **`sessionEpoch` monotonik** pada setiap `saveTokens()` & `clearTokens()`).
   - `AuthInterceptor` (*code-aware granular refresh* `1A` pada `401 TOKEN_EXPIRED`, `Completer<bool>` *single-flight lock* + *dedicated refresh `Dio`*, cek `currentEpoch == requestEpoch`, cek `currentAccessToken != sentAccessToken`, predikat `shouldAttachAuth` anti-token dorman di mode `Guest`, bypass URI ter-normalisasi termasuk `/health`, & dukungan `extra['skipAuthRefresh']`).
   - `SessionExpiryNotifier` (`StreamController<SessionExpiredEvent>`) sebagai pemutus siklus DI `DioClient ↔ AuthInterceptor ↔ AuthSessionCubit`.
   - `AppFailure` (`AuthFailure` `401`, `ForbiddenFailure` `403` — `3A`) & `DioErrorMapper`.
2. **Alur Autentikasi Penuh (`mobile/lib/features/auth/`):**
   - `SplashPage` (`bootstrap()` otomatis dengan `minSplashDuration` injectable — tanpa layar penahan offline). Jika `bootstrap()` gagal karena `NetworkFailure`/`RateLimitFailure` (`429`)/`ServerFailure`, token lokal **tetap tidak dihapus** dan aplikasi langsung masuk `/home` dalam state `AuthSessionGuest(isOffline: true)` sambil menampilkan **banner offline tipis + tombol `Coba Lagi`** di dalam shell (**Opsi B** — kode tetap minimalis tanpa cache profil lokal).
   - `LoginPage`, `RegisterPage` (heading `Buat Akun` tanpa diksi role publik, hanya 3 field: Nama, Email, Kata Sandi — No WA wajib diisi di Buku Alamat `E1-S3`), `ForgotPasswordPage` (saat `200` otomatis pindah ke `ResetPasswordPage`), `ResetPasswordPage` (oper `email` + `otpJustSent` via `state.extra` null-safe tanpa PII di URL, tampilkan banner sukses pasca-kirim + *countdown* live TTL **10 menit** & cooldown kirim ulang **60 detik** sinkron `PasswordResetService.php`), `ChangePasswordPage` (`4A` langsung menimpa token lokal), & `Logout` (`A2` *Explicit Refresh-Then-Logout* agar 0 token yatim 7 hari di MySQL).
3. **Shell Navigasi Adaptif & RBAC Router (`mobile/lib/features/shell/` & `app_router.dart`):**
   - `AppRoutes` (konstanta seluruh rute termasuk 9 path Admin), `GoRouterRefreshStream`, `RedirectSanitizer` (`2A` whitelist `?redirect=...`), rute `/` ➔ `/splash` + `errorBuilder`, root `BlocListener` (`ScaffoldMessengerKey`) konsumer `AuthSessionGuest.notice` + `clearNotice()`, serta satu tombol `←` kiri atas pada Login/Register yang otomatis memanggil `context.canPop() ? context.pop() : context.go('/home')`.
   - **Etalase 4 Tab** (`StatefulShellRoute.indexedStack`: `Beranda | Favorit | Pesanan | Akun` + App Bar Keranjang/Notif + *Inline `GuestPromptView`*), **Mode Admin Adaptif** (`Staff` 4 modul vs `Owner` 9 modul dengan pagar `/admin/owner/*`), serta `/diagnostics/health`.
4. **Kepatuhan Visual & Pengujian:** Standardisasi `AppTheme.light` (`4A`, override Material 3 `navigationBarTheme` tinggi `68 px` & `inputDecorationTheme`), *Visual Contract* 5 layar kunci di Penpot (`/prototype`) sesuai `.agents/rules/DESIGN.md`, *Strict TDD* (`Unit`, `BLoC/Cubit`, `Widget`, & *Flutter Golden Tests*), serta verifikasi manual E2E SMTP Sandbox (*Mailtrap*).

**Batas Tegas (*Out of Scope*):**
- **0 perubahan kode produksi di `backend/`** & **0 perubahan di `docs/api/openapi.json`**.
- **0 implementasi konten fitur Epik lanjutan:** Katalog/Pencarian (`E2-S3`), Edit Profil/Buku Alamat/FAQ-WA (`E1-S3`), Keranjang/Checkout/Midtrans (`E2-S4`–`E2-S6`), serta CRUD produk/pesanan Admin (`E2-S1`–`E2-S2`).
- **0 kebocoran *Non-Goals* `PRD.md`:** Tidak ada Dark Mode, tidak ada multi-bahasa, tidak ada registrasi `Staff`/`Owner` publik, tidak ada OAuth sosial, dan **0 AI-Slop**.

---

## 2. Peta Berkas Terdampak (*Blast Radius* — Terbagi 2 Sub-PR `B2`)

### A. Berkas Eksisting yang Dimodifikasi *(Waspada Regresi)*
| Berkas | Sub-PR | Perubahan Utama | Risiko Regresi yang Dijaga |
| :--- | :---: | :--- | :--- |
| `mobile/pubspec.yaml` (+ `pubspec.lock`) | `1` | Menambah `flutter_secure_storage` | `flutter analyze` & seluruh suite tes `E1-S1` tetap 100% hijau |
| `mobile/android/app/src/main/AndroidManifest.xml` | `1` | Menetapkan `android:allowBackup="false"` pada `<application>` | Mencegah kebocoran & korup berkas enkripsi token via Google Drive/ADB backup |
| `mobile/lib/core/error/app_failure.dart` | `1` | Menambah `AuthFailure` (`401`) & `ForbiddenFailure` (`403`) pada `sealed class AppFailure` (`3A`) | `NetworkFailure`, `ValidationFailure`, `RateLimitFailure`, & `ServerFailure` (`500`/`503`) tetap identik |
| `mobile/lib/core/error/dio_error_mapper.dart` | `1` | Memetakan HTTP `401` ➔ `AuthFailure` & `403` ➔ `ForbiddenFailure` dengan `code` granular | `dio_error_mapper_test.dart` (`404`, `422`, `429`, `500`, `503`, HTML `502`) tetap 100% lolos |
| `mobile/lib/core/network/dio_client.dart` | `1` | Mendukung pendaftaran `AuthInterceptor` & pembuatan *dedicated refresh `Dio`* (tanpa interceptor auth) | `HealthRepositoryImpl` tetap memakai `dioClient.dio` tanpa perubahan signature |
| `mobile/lib/core/theme/app_theme.dart` | `1` | Menambah `inputDecorationTheme`, `outlinedButtonTheme`, `textButtonTheme`, & `navigationBarTheme` (`height: 68`, `surfaceTintColor: transparent`) | `app_theme_test.dart` & `health_check_page_golden_test.dart` tetap 100% identik |
| `mobile/test/unit/dio_error_mapper_test.dart` | `1` | Menambah test case pemetaan `401` (`AuthFailure`) & `403` (`ForbiddenFailure`) | Seluruh 7 tes lama di berkas ini tidak diubah |
| `mobile/lib/core/router/app_router.dart` | `2` | Router lengkap (`/`, `/splash`, auth, `StatefulShellRoute` Etalase 4 Tab, `/admin/*`, `/admin/owner/*`, `/diagnostics/health`, `errorBuilder`) | `HealthCheckPage` tetap dapat diakses di `/diagnostics/health` |
| `mobile/lib/app.dart` & `mobile/lib/main.dart` | `2` | Merangkai DI (`SecureTokenStorage`, `SessionExpiryNotifier`, `DioClient`, `AuthRepositoryImpl`, `AuthSessionCubit`, `ScaffoldMessengerKey`, & `AppRouter`) dengan `dispose()` bersih | `TunasMekarJayaApp` tetap terkunci `ThemeMode.light` & mendukung DI untuk pengujian |

### B. Berkas Baru per Sub-PR (`B2`)
#### Sub-PR 1 (`E1-S2b-1` — Core Auth Engine, Storage, Theme, & 6 Layar Auth):
- **Core Storage & Network:**
  - `mobile/lib/core/storage/token_storage.dart`
  - `mobile/lib/core/network/session_expiry_notifier.dart`
  - `mobile/lib/core/network/auth_interceptor.dart`
- **Fitur Auth — Domain & Data:**
  - `mobile/lib/features/auth/domain/auth_user.dart`
  - `mobile/lib/features/auth/domain/auth_tokens.dart` *(dengan `toString()` redacted)*
  - `mobile/lib/features/auth/domain/auth_session_result.dart`
  - `mobile/lib/features/auth/domain/auth_repository.dart`
  - `mobile/lib/features/auth/domain/auth_form_validator.dart`
  - `mobile/lib/features/auth/data/auth_user_model.dart`
  - `mobile/lib/features/auth/data/auth_tokens_model.dart`
  - `mobile/lib/features/auth/data/auth_remote_datasource.dart`
  - `mobile/lib/features/auth/data/auth_repository_impl.dart`
- **Fitur Auth — Presentation (Cubits, Widgets, 6 Layar Auth):**
  - `mobile/lib/features/auth/presentation/cubit/auth_session_state.dart` & `auth_session_cubit.dart`
  - `mobile/lib/features/auth/presentation/cubit/login_state.dart` & `login_cubit.dart`
  - `mobile/lib/features/auth/presentation/cubit/register_state.dart` & `register_cubit.dart`
  - `mobile/lib/features/auth/presentation/cubit/forgot_password_state.dart` & `forgot_password_cubit.dart`
  - `mobile/lib/features/auth/presentation/cubit/reset_password_state.dart` & `reset_password_cubit.dart`
  - `mobile/lib/features/auth/presentation/cubit/change_password_state.dart` & `change_password_cubit.dart`
  - `mobile/lib/features/auth/presentation/widgets/auth_text_field.dart`
  - `mobile/lib/features/auth/presentation/pages/splash_page.dart`
  - `mobile/lib/features/auth/presentation/pages/login_page.dart`
  - `mobile/lib/features/auth/presentation/pages/register_page.dart`
  - `mobile/lib/features/auth/presentation/pages/forgot_password_page.dart`
  - `mobile/lib/features/auth/presentation/pages/reset_password_page.dart`
  - `mobile/lib/features/auth/presentation/pages/change_password_page.dart`
- **Tests Sub-PR 1 (`Strict TDD`):**
  - `mobile/test/fixtures/auth_responses.dart`
  - `mobile/test/unit/auth_models_test.dart`
  - `mobile/test/unit/auth_form_validator_test.dart`
  - `mobile/test/unit/auth_interceptor_test.dart`
  - `mobile/test/unit/auth_repository_impl_test.dart`
  - `mobile/test/bloc/auth_session_cubit_test.dart`
  - `mobile/test/bloc/login_cubit_test.dart`
  - `mobile/test/bloc/register_cubit_test.dart`
  - `mobile/test/bloc/password_reset_cubits_test.dart`
  - `mobile/test/bloc/change_password_cubit_test.dart`
  - `mobile/test/widget/auth_pages_test.dart`

#### Sub-PR 2 (`E1-S2b-2` — Router Guard, Shell Etalase 4 Tab, Mode Admin Staff/Owner, & Golden Tests):
- **Router & Konstanta:**
  - `mobile/lib/core/router/app_routes.dart`
  - `mobile/lib/core/router/go_router_refresh_stream.dart`
  - `mobile/lib/core/router/redirect_sanitizer.dart`
- **Shell Navigasi & Guest Prompt:**
  - `mobile/lib/features/auth/presentation/widgets/guest_prompt_view.dart`
  - `mobile/lib/features/shell/presentation/pages/customer_shell_page.dart`
  - `mobile/lib/features/shell/presentation/widgets/account_tab_view.dart`
  - `mobile/lib/features/shell/presentation/widgets/shell_placeholder_view.dart`
  - `mobile/lib/features/shell/presentation/pages/admin_shell_page.dart`
- **Tests Sub-PR 2 (`Strict TDD` + *Flutter Golden Tests*):**
  - `mobile/test/unit/redirect_sanitizer_test.dart`
  - `mobile/test/widget/shell_navigation_test.dart`
  - `mobile/test/golden/auth_and_shell_golden_test.dart` (+ PNG goldens 5 layar kunci)

---

## 3. 🎨 Kontrak Antarmuka *(Input Wajib untuk `/prototype` & Visual Contract Gate)*

### 3.1 Daftar Field Data yang Sah Tampil (100% Sinkron `docs/api/openapi.json` & Kanvas Penpot v2)
- **`SplashPage`:** Logo resmi **Tunas Mekar Jaya** (`logobunga 1`), nama brand *"Tunas Mekar Jaya"*, tagline *"Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya"*, indikator loading ringan (otomatis redirect tanpa layar offline penahan — **Opsi B**).
- **`LoginPage`:** Logo ringkas, input `email` (`maxLength: 191`), input `password` (`maxLength: 72`, `obscureText`, `autocorrect: false`, `enableSuggestions: false`, toggle visibilitas), satu tombol `←` kiri atas (`canPop() ? pop() : go('/home')`), pesan error global (`401`/`429`) & `fieldErrors` (`422`).
- **`RegisterPage`:** Heading `Buat Akun` (nol diksi role publik), 3 input ringkas: `name` (`minLength: 2`, `maxLength: 120`), `email`, dan `password` (`8–72` char, `autocorrect: false`, `enableSuggestions: false`), satu tombol `←` kiri atas (`canPop() ? pop() : go('/home')`), & `fieldErrors` (`422`). *(Input No WA/HP ditiadakan dari Register — backend `permit_empty` menyimpan `phone = null`, sedangkan nomor kontak penerima wajib diisi pada Buku Alamat / tabel `addresses` di `E1-S3` sesuai `PRD.md` `FR-6`.)*
- **`ForgotPasswordPage`:** Pengantar 1 kalimat bersih tanpa teks redundan, input `email`, tombol `Kirim Kode OTP`, banner error (`422`/`429`/`503`), & tautan `Sudah punya kode OTP? Masukkan di sini`. Saat server membalas `200`, otomatis navigasi ke `ResetPasswordPage` dengan `extra: ResetPasswordArgs(email: ..., otpJustSent: true)`.
- **`ResetPasswordPage`:** Banner konfirmasi hijau anti-enumerasi (hanya muncul saat `otpJustSent == true`), field `email` (diisi dari `ResetPasswordArgs` via `state.extra` null-safe — 0 PII di query URL), input `otp` (6 digit numerik dengan `AppTypography.tabularMeta` — `tabularFigures`), baris timer mundur live (`Berlaku 09:45` dari 10 menit sinkron `OTP_TTL_MINUTES=10` & `Kirim ulang dalam 00:45` dari 60 detik sinkron `OTP_COOLDOWN_SECONDS=60` ➔ berubah menjadi tautan aktif `Kirim Ulang Kode` saat `00:00`), input `new_password` (`8–72` char, `autocorrect: false`, `enableSuggestions: false`), & `fieldErrors` (`422`).
- **`ChangePasswordPage`:** Input `current_password` (`maxLength: 72`), input `new_password` (`8–72` char), & `fieldErrors` (`422`, termasuk `current_password`).
- **`CustomerShellPage` (4 Tab: `Beranda | Favorit | Pesanan | Akun`):**
  - App Bar: judul layar aktif + ikon `Keranjang` & ikon `Notifikasi` (*touch target* `48×48 px`), ditambah **banner offline inline tipis** (`Tidak ada koneksi internet` + tombol `Coba Lagi`) saat `AuthSessionGuest.isOffline == true` (**Opsi B**).
  - Tab `Akun` (`Customer` terautentikasi): `user.name`, `user.email`, `user.phone` (jika ada) — **tanpa badge/label role publik** — menu `Ubah Kata Sandi`, & tombol `Keluar`.
  - Tab `Favorit` / `Pesanan` / `Akun` (`Guest`): `GuestPromptView` (*ikon garis tipis + judul + 1 kalimat ajakan + tombol `Masuk` & `Daftar Akun`*).
- **`AdminShellPage` (`Staff` vs `Owner`):**
  - Header profil admin: `user.name`, `user.email`, label peran fungsional (`Staff Operasional` / `Pemilik Toko` — khusus Mode Admin).
  - Daftar menu `Staff` (4 modul operasional): `Dashboard` (`/admin`), `Katalog & Stok` (`/admin/catalog`), `Pesanan Masuk` (`/admin/orders`), `Ulasan Pembeli` (`/admin/reviews`) + `Ubah Kata Sandi` (`/admin/change-password`) & `Keluar`.
  - Tambahan menu eksklusif `Owner` (+5 modul): `Persetujuan Batal & Refund` (`/admin/owner/cancellations`), `Voucher Diskon` (`/admin/owner/vouchers`), `Akun Karyawan` (`/admin/owner/staff`), `Pengaturan Toko` (`/admin/owner/settings`), `Laporan Penjualan` (`/admin/owner/reports`).

### 3.2 Daftar Tombol Aksi & Handler / Endpoint Tujuan
| Layar | Label Tombol / Tautan | Handler / Endpoint Tujuan |
| :--- | :--- | :--- |
| `CustomerShellPage` (Banner Offline `Opsi B`) | `Coba Lagi` | `AuthSessionCubit.retryBootstrap()` (`GET /api/v1/auth/me` tanpa memantul ke `/splash`) |
| `LoginPage` | `←`, `Masuk`, `Lupa Kata Sandi?`, `Daftar Sekarang` | `canPop() ? pop() : go('/home')`, `LoginCubit.submit()` (`POST /api/v1/auth/login`), `/forgot-password`, `/register?redirect=...` |
| `RegisterPage` | `←`, `Daftar`, `Sudah punya akun? Masuk` | `canPop() ? pop() : go('/home')`, `RegisterCubit.submit()` (`POST /api/v1/auth/register`), `/login?redirect=...` |
| `ForgotPasswordPage` | `Kirim Kode OTP`, `Sudah punya kode OTP? Masukkan di sini` | `ForgotPasswordCubit.submit()` (`POST /api/v1/auth/forgot-password` ➔ auto-pindah `/reset-password` dengan `extra: ResetPasswordArgs(email, otpJustSent: true)`), `/reset-password` (`extra: ResetPasswordArgs(email)`) |
| `ResetPasswordPage` | `Kirim Ulang Kode` *(aktif pasca-cooldown 60 dtk)*, `Simpan Kata Sandi Baru` | `ResetPasswordCubit.resendOtp()` (`POST /api/v1/auth/forgot-password` + reset timer), `ResetPasswordCubit.submit()` (`POST /api/v1/auth/reset-password`) ➔ `/login` |
| `ChangePasswordPage` | `Simpan Kata Sandi` | `ChangePasswordCubit.submit()` (`PUT /api/v1/auth/password`, timpa token lokal `4A`) |
| `GuestPromptView` | `Masuk`, `Daftar Akun` | `/login?redirect=<currentPath>`, `/register?redirect=<currentPath>` |
| `CustomerShellPage` App Bar | Ikon `Keranjang`, Ikon `Notifikasi` | Jika `Guest` ➔ `/login?redirect=/cart` atau `/notifications`; jika `Customer` ➔ `/cart` atau `/notifications` |
| `AccountTabView` & `AdminShellPage` | `Ubah Kata Sandi`, `Keluar` | `/account/change-password` atau `/admin/change-password`, `AuthSessionCubit.logout()` (`POST /api/v1/auth/logout` dengan `A2`) |

### 3.3 Spesifikasi 5 State Wajib (*DESIGN.md*)
1. **Default / Populated:** Kanvas `#FFFFFF`, kartu datar ber-border `1 px #E5E5E5` (`radiusCard: 12 px`), CTA utama `#000000` teks `#FFFFFF` (`minTapTarget: 48 px`, `radiusButton: 8 px`), tautan `#19499F`, *Bottom Nav* tinggi `68 px` tanpa tint M3 (`surfaceTintColor: Colors.transparent`), jarak 8-Point Grid (`screenMargin: 16 px`).
2. **Loading:** *Double-submit lock* — tombol submit nonaktif (`onPressed: null`) menampilkan `CircularProgressIndicator` ringkas 18–20 px; Splash menampilkan indikator progres tenang tanpa berkedip.
3. **Empty:** `GuestPromptView` (ikon garis tipis + 1 kalimat jelas + CTA `Masuk` & `Daftar Akun`) untuk tab terproteksi `Guest`, serta `ShellPlaceholderView` bersih siap sambung untuk tab/modul yang akan diisi di `E1-S3` dan Epik 2.
4. **Error:** Pesan field `422` tepat di bawah input terkait (`#B42318`); banner error global empatik (`#B42318` border halus) untuk `401`, `429`, `503`, atau `NetworkFailure`; root `ScaffoldMessengerKey` menampilkan `AuthSessionGuest.notice` (alasan *session expired*) lalu memanggil `clearNotice()`; saat offline pada *boot* (**Opsi B**), `CustomerShellPage` menampilkan banner tipis `Tidak ada koneksi internet` + tombol `Coba Lagi` tanpa menghapus token lokal.
5. **Focus / Disabled:** *Focus ring* `2 px #19499F` pada input & tombol; tombol nonaktif berubah ke `AppColors.borderSubtle` teks `AppColors.inkSecondary` selama request aktif.

### 3.4 *Visual Scope Lock* (Larangan Ketat di Kanvas Penpot & Kode)
- **HARAM** menambahkan *badge* promosi palsu (*"✨ Segar"*, *"🌿 Eco"*), emoji dekoratif, gradasi neon, bayangan tebal (`shadow-2xl`), *Dark Mode* toggle (`DESIGN.md` & `PRD.md` `RULE-15`), maupun diksi/badge role (`Pembeli`) di layar publik.
- **HARAM** menambahkan tombol Login Google/Apple/Sosial, opsi COD, tab ke-5 (`Katalog`) di Bottom Nav (`DEC-10`), tombol "Mulai" penghambat di Splash (`DEC-9`), atau layar offline penahan di Splash (**Opsi B**).
- **HARAM** menampilkan atau merender menu eksklusif `Owner` (*Persetujuan Batal/Refund, Voucher, Karyawan, Pengaturan Toko, Laporan*) dalam kondisi nonaktif/abu-abu di layar `Staff` — menu tersebut wajib **tidak dirender sama sekali** untuk `Staff` (`RULE-11`).

### 3.5 Prototype Manifest (`✅ VISUAL CONTRACT: PASS`)
- **Penpot Page & File:** `v2 — E1-S2b Auth & Shell` ([Workspace Penpot](https://design.penpot.app/?screen=workspace&team-id=110d30a4-9d92-80de-8008-f162bb3ff544&file-id=3db45ae8-1dfd-81ce-8009-0723454480b9&page-id=27755773-e7cd-809c-8009-0bbb90f426eb), `file-id: 3db45ae8-1dfd-81ce-8009-0723454480b9`, `page-id: 27755773-e7cd-809c-8009-0bbb90f426eb`)
- **Daftar 22 Board/Frame (`402 × 874 px`, *Satu Frame = Satu State*):**
  - Auth (`01`–`06b`): `01 — Splash (Loading)`, `02a — Login (Default)`, `02b — Login (Loading)`, `02c — Login (Error 422 & Focus)`, `03a — Register (Default)`, `03b — Register (Error 422)`, `04 — Lupa Kata Sandi (Default)`, `05a — Reset Kata Sandi (Pasca-Kirim OTP)`, `05b — Reset Kata Sandi (Siap Kirim Ulang & Error)`, `06a — Ubah Kata Sandi (Default)`, `06b — Ubah Kata Sandi (Error 422)`.
  - Shell Etalase Guest (`07a`–`07e`): `07a — Etalase: Beranda (Guest)`, `07b — Etalase: Beranda (Banner Offline)`, `07c — Etalase: Favorit (Guest Prompt)`, `07d — Etalase: Pesanan (Guest Prompt)`, `07e — Etalase: Akun (Guest Prompt)`.
  - Shell Etalase Customer (`08a`–`08d`): `08a — Etalase: Beranda (Customer)`, `08b — Etalase: Favorit (Customer)`, `08c — Etalase: Pesanan (Customer)`, `08d — Etalase: Akun (Customer)`.
  - Mode Admin (`09`–`10`): `09 — Mode Admin (Staff — 4 Modul)`, `10 — Mode Admin (Owner — 9 Modul)`.
- **Daftar *Play Flow* & Cakupan Wiring:**
  1. `1. Etalase & Auth (Customer/Guest)` (Start: `01 — Splash (Loading)`)
  2. `2. Mode Admin (Staff vs Owner)` (Start: `09 — Mode Admin (Staff — 4 Modul)`)
  - **Cakupan:** `144 wired, 0 missing` (`22 / 22` frame terjangkau, `0` *unreachable*, `0` *Copy Leak*, `0` *AI-Slop*).
- **Rekonsiliasi Konstanta Backend (`🟢 Verified`):**
  - `OTP_TTL_MINUTES = 10` (`backend/app/Services/PasswordResetService.php:39`) ➔ selaras dengan `Berlaku 09:45` / `07:12` (< 10 menit) pada `05a`/`05b`.
  - `OTP_COOLDOWN_SECONDS = 60` (`backend/app/Services/PasswordResetService.php:40`) ➔ selaras dengan `Kirim ulang dalam 00:45` ➔ `Kirim Ulang Kode` pada `05a`/`05b`.
  - Validasi panjang sandi `8–72` & OTP `6 digit` (`backend/app/Validation/AuthValidationRules.php`) ➔ selaras dengan label & helper text `03a`/`05a`/`06a`.
- **Pengecualian Non-Kontrak (`[PROTOTYPE-ONLY]`):** Panel `[PROTOTYPE-ONLY] Simulasi Flow Demo` (tombol simulasi state & pengalih peran cepat di `01`, `02a`–`02c`, `03a`–`03b`, `05a`–`05b`, `06a`–`06b`, `07a`–`07b`, `07e`, `08a`, `08d`, `09`, `10`) hanya dipakai untuk simulasi Play Mode di Penpot dan **DILARANG** masuk ke kode produksi Flutter.
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(Terverifikasi terhadap `DESIGN.md` & `docs/specs/issue-05-feat-mobile-auth-shell-navigation.md`. **Pembaruan Struktur P1 + R1 (2026-12-07):** Halaman lama `v2 — E1-S2b Auth & Shell` dipecah berdasarkan peran menjadi `v2 — Customer App` [Flow `1. Customer App (Etalase, Auth, Akun)`, tanpa tombol lintas-Admin] dan `v2 — Mode Admin` [diawali klon 1:1 `01 — Splash (Loading)` & `02a — Login (Default)` identik dengan 1 APK tunggal menuju `09 — Mode Admin (Staff — 4 Modul)` dan `10 — Mode Admin (Owner — 9 Modul)` dalam Flow `Mode Admin (Staff vs Owner)`, tanpa tombol `Mode Customer`]).*

---

## 4. Rencana Implementasi *Bottom-Up*

### Lapisan 4 — Kontrak Visual (`/prototype` via Penpot MCP — Selesai di Halaman `v2 — E1-S2b Auth & Shell`)
1. Susun **10 layar acuan `402 × 874 px`** di kanvas Penpot menggunakan token [docs/design/design-tokens.css](../../docs/design/design-tokens.css) & aset logo asli `logobunga 1` (`01 Splash`, `02 Login`, `03 Register` 3 field, `04 Lupa Kata Sandi`, `05 Reset Kata Sandi (OTP & Countdown)`, `06 Ubah Kata Sandi`, `07 Etalase 4 Tab Guest + Banner Offline`, `08 Etalase 4 Tab Akun`, `09 Mode Admin Staff 4 Modul`, `10 Mode Admin Owner 9 Modul`).
2. Verifikasi **Zero AI-Slop** & *Visual Contract Gate* bersama developer sebelum menulis kode Dart.

### Lapisan 5 (Sub-PR 1 — `E1-S2b-1`) — Dependensi, Storage, Error, Network, Auth Domain/Data, Cubits, Theme, & 6 Layar Auth
1. **Dependensi & Android Manifest:**
   - Pasang `flutter_secure_storage` via `flutter pub add flutter_secure_storage`.
   - Set `android:allowBackup="false"` pada `<application>` di `mobile/android/app/src/main/AndroidManifest.xml`.
2. **Storage (`core/storage/token_storage.dart`):**
   - Interface `TokenStorage`: `int get sessionEpoch`, `Future<String?> readAccessToken()`, `Future<String?> readRefreshToken()`, `Future<void> saveTokens(AuthTokens tokens)`, `Future<void> clearTokens()`.
   - `SecureTokenStorage`: memakai `FlutterSecureStorage` dengan `AndroidOptions` & `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`.
   - **Monotonic `sessionEpoch`:** Naikkan `_sessionEpoch++` pada **setiap** `saveTokens()` **dan** `clearTokens()`.
   - ***Self-Healing* Penuh:** Bungkus `read*()`, `saveTokens()` (saat `PlatformException`, panggil `_safeDeleteAll()` lalu retry tulis 1×), dan `clearTokens()` (guard `try/catch (PlatformException)` pada `deleteAll()`) agar Android KeyStore korup tidak pernah menyebabkan crash.
3. **Error Mapping (`core/error/app_failure.dart` & `dio_error_mapper.dart` — `3A`):**
   - Tambah `AuthFailure` (`statusCode = 401`, `code` granular) dan `ForbiddenFailure` (`statusCode = 403`, `code = 'FORBIDDEN'`). Pertahankan `500` & `503` pada `ServerFailure`.
4. **Pemutus Siklus DI & *Single-Flight Refresh* (`core/network/session_expiry_notifier.dart`, `auth_interceptor.dart`, `dio_client.dart` — `1A`):**
   - `SessionExpiryNotifier` membungkus `StreamController<SessionExpiredEvent>.broadcast()` (dengan `notify(code, message)` & `dispose()`).
   - Daftar bypass publik ter-normalisasi (memeriksa `options.uri.path` tanpa trailing `/`, cocok untuk `/path` maupun `/api/v1/path`): `/health`, `/auth/register`, `/auth/login`, `/auth/refresh`, `/auth/forgot-password`, `/auth/reset-password`, atau `options.extra['skipAuth'] == true`.
   - `onRequest`: jika `!isPublicBypass && shouldAttachAuth()`, baca `requestEpoch = tokenStorage.sessionEpoch` & `accessToken = await tokenStorage.readAccessToken()`; bila tidak kosong, pasang `Authorization: Bearer $accessToken` dan simpan `options.extra['requestEpoch'] = requestEpoch`, `options.extra['sentAccessToken'] = accessToken`.
   - `onError`:
     - Abaikan rute bypass publik.
     - Jika status `401`:
       - Baca `code` dari `response.data['code']`, `requestEpoch = options.extra['requestEpoch']`, `sentAccessToken = options.extra['sentAccessToken']`, & `alreadyRetried = options.extra['retried'] == true`.
       - **Cek `sessionEpoch` dulu:** Jika `requestEpoch != null && tokenStorage.sessionEpoch != requestEpoch`, berarti sesi sudah berubah (`changePassword` / login baru / logout) ➔ **JANGAN** hapus storage dan **JANGAN** panggil `sessionExpiryNotifier`! Teruskan error apa adanya.
       - **Cabang `TOKEN_EXPIRED` (hanya jika `!alreadyRetried && options.extra['skipAuthRefresh'] != true`):**
         1. Cek `currentAccessToken = await tokenStorage.readAccessToken()`; bila `currentAccessToken != null && currentAccessToken != sentAccessToken`, langsung retry 1× dengan `currentAccessToken` (tanpa memanggil `/auth/refresh` lagi!).
         2. Cek `refreshToken = await tokenStorage.readRefreshToken()`; bila `null`/kosong ➔ cek `tokenStorage.sessionEpoch == requestEpoch`, clear & notify `sessionExpiryNotifier` tanpa hit jaringan.
         3. Masuk `Completer<bool>? _activeRefresh` + *dedicated refresh `Dio`* ke `POST /auth/refresh`:
            - Sukses `200`: hanya simpan token baru jika `tokenStorage.sessionEpoch == requestEpoch` (anti *zombie session* & *cross-session bleed*), lalu retry request dengan `extra['retried'] = true` & `Authorization` baru.
            - Gagal `401` (`REFRESH_TOKEN_REUSED`/`REFRESH_TOKEN_INVALID`/`ACCOUNT_INACTIVE`): hanya clear & notify jika `tokenStorage.sessionEpoch == requestEpoch`.
            - Gagal jaringan (`NetworkFailure`): jangan hapus token, teruskan error apa adanya.
       - **Cabang Terminal `401` (`ACCOUNT_INACTIVE`, `TOKEN_INVALID`, `REFRESH_TOKEN_REUSED`, `UNAUTHORIZED`) — berlaku meski `alreadyRetried == true`:**
         - Jika `tokenStorage.sessionEpoch == requestEpoch`, hapus `TokenStorage` & panggil `sessionExpiryNotifier.notify(code, message)`.
5. **Domain, Data, Validasi, & Logout `A2` (`features/auth/domain/` & `data/`):**
   - `AuthTokens` meng-override `toString() => 'AuthTokens(redacted)'` (anti bocor token ke log/test output!).
   - `AuthUserModel.fromJson`: tolak `role` di luar `{'customer', 'staff', 'owner'}` & pastikan `is_active` bertipe `bool` (lempar `FormatException` bila tidak valid).
   - `AuthFormValidator` (`4A`): `validateName` (trim, 2–120 char, tolak `\r\n\x00-\x1F\x7F`), `validateEmail` (trim, format valid, maks. 191), `validateLoginPassword` (1–72 char, **TIDAK di-trim**), `validateNewPassword` (8–72 char, **TIDAK di-trim**), `validateOtp` (`/^\d{6}$/`). *(Tanpa validator `phone` karena Register tidak mengumpulkan No WA.)*
   - `AuthRepositoryImpl`:
     - `login`/`register`: simpan token via `tokenStorage.saveTokens(...)` (menaikkan `sessionEpoch`).
     - `changePassword`: panggil `PUT /auth/password`, langsung timpa `tokenStorage.saveTokens(newTokens)` (`4A`, menaikkan `sessionEpoch` sehingga request paralel `401 TOKEN_INVALID` lama tidak menghancurkan sesi baru!).
     - **`logout()` (`A2` — Explicit Refresh-Then-Logout):**
       1. Baca `refreshToken` saat ini; bila tersedia, kirim `POST /auth/logout` dengan `extra: {'skipAuthRefresh': true}`.
       2. Jika server membalas `401 TOKEN_EXPIRED`: panggil `refreshDio.post('/auth/refresh', data: {'refresh_token': refreshToken})` 1× eksplisit; bila sukses mendapat `newTokens`, kirim `POST /auth/logout` dengan header `Bearer ${newTokens.accessToken}`, body `{'refresh_token': newTokens.refreshToken}`, & `extra: {'skipAuthRefresh': true}` — menjamin **0 token yatim 7 hari di MySQL**!
       3. Dalam `finally { await tokenStorage.clearTokens(); }` (selalu membersihkan storage lokal meski jaringan gagal).
6. **State Management & 6 Layar Auth (`features/auth/presentation/`):**
   - `AuthSessionCubit` (`minSplashDuration` injectable default `Duration(milliseconds: 1200)`): hanya punya **3 state ramping** (`AuthSessionBootstrapping`, `AuthSessionAuthenticated(user)`, `AuthSessionGuest({notice, isOffline = false, isRetryingOffline = false})`). Subscribe `sessionExpiryNotifier.stream` (cancel di `close()`), `bootstrap()`, `retryBootstrap()`, `onAuthenticated(user)`, `clearNotice()`, `logout()`. Di `bootstrap()`, cek `accessToken` **dan** `refreshToken`, lalu exhaustive `switch (failure)` pada hasil `fetchCurrentUser()`: `AuthFailure` ➔ clear & `AuthSessionGuest()`; `NetworkFailure` / `RateLimitFailure` (`429`) / `ServerFailure` ➔ **jangan hapus token**, langsung emit `AuthSessionGuest(isOffline: true)` (**Opsi B**, langsung masuk `/home` + banner offline inline). Ekspos getter `bool get shouldAttachAuth => state is AuthSessionAuthenticated || state is AuthSessionBootstrapping || (state is AuthSessionGuest && (state as AuthSessionGuest).isRetryingOffline);` agar tombol `Coba Lagi` tetap bisa mengirim token dorman tanpa memantul ke `/splash`!
   - 5 Form Cubit ramping (`LoginCubit`, `RegisterCubit`, `ForgotPasswordCubit`, `ResetPasswordCubit`, `ChangePasswordCubit`) — **haram menyimpan password mentah di dalam state Cubit**; wajib *double-submit guard* & `isClosed` guard. Khusus `ResetPasswordCubit` menjalankan `Timer.periodic(Duration(seconds: 1))` ringan (wajib di-`cancel()` di `close()`) saat `otpJustSent == true` untuk menghitung mundur TTL OTP (`600` dtk ➔ `0`, sinkron `OTP_TTL_MINUTES=10`) dan cooldown kirim ulang (`60` dtk ➔ `0`, sinkron `OTP_COOLDOWN_SECONDS=60`) serta menyediakan aksi `resendOtp()`.
   - Standardisasi `AppTheme.light` (`inputDecorationTheme`, `outlinedButtonTheme`, `textButtonTheme`, `navigationBarTheme` tinggi `68 px`, `surfaceTintColor: Colors.transparent`).
   - 6 Halaman Auth + `AuthTextField` (`< 250` baris/berkas, `TextEditingController` di-`dispose()` bersih, `autocorrect: false` & `enableSuggestions: false` pada password, satu tombol `←` kiri atas yang memanggil `context.canPop() ? context.pop() : context.go('/home')`).

### Lapisan 6 (Sub-PR 2 — `E1-S2b-2`) — Router Guard, Shell Etalase 4 Tab, Mode Admin, & Golden Tests
1. **Konstanta Rute & Sanitizer (`core/router/app_routes.dart`, `go_router_refresh_stream.dart`, `redirect_sanitizer.dart` — `2A`):**
   - `AppRoutes` mendaftarkan seluruh rute kanonik (`/`, `/splash`, `/login`, `/register`, `/forgot-password`, `/reset-password`, `/home`, `/favorites`, `/orders`, `/account`, `/account/change-password`, `/cart`, `/notifications`, `/diagnostics/health`, serta 9 path Admin: `/admin`, `/admin/catalog`, `/admin/orders`, `/admin/reviews`, `/admin/change-password`, `/admin/owner/cancellations`, `/admin/owner/vouchers`, `/admin/owner/staff`, `/admin/owner/settings`, `/admin/owner/reports`).
   - `sanitizeCustomerRedirect(String? raw)`: whitelist eksak `{'/home', '/favorites', '/orders', '/account', '/cart', '/notifications'}` ➔ fallback `'/home'`.
2. **Router & Root Wiring (`app_router.dart`, `app.dart`, `main.dart`):**
   - Rute `/` redirect ke `/splash`, + `errorBuilder` ramah (kompatibel `flutter run -d chrome` & deep link invalid).
   - `StatefulShellRoute.indexedStack` untuk 4 Tab Etalase + cabang `/admin/*` & pagar `/admin/owner/*` khusus `Owner` (`RULE-11`).
   - Root `BlocListener<AuthSessionCubit, AuthSessionState>` memakai `GlobalKey<ScaffoldMessengerState>` untuk menampilkan `AuthSessionGuest.notice` (alasan sesi berakhir) lalu memanggil `authSessionCubit.clearNotice()`.
   - Wiring `shouldAttachAuth: () => authSessionCubit.shouldAttachAuth` pada `AuthInterceptor`.
   - `dispose()` bersih untuk `GoRouter`, `GoRouterRefreshStream`, `SessionExpiryNotifier`, & `AuthSessionCubit`.
3. **Komponen Shell & Golden Tests (`features/shell/presentation/` & `mobile/test/golden/`):**
   - `GuestPromptView`, `CustomerShellPage`, `AccountTabView`, `ShellPlaceholderView`, `AdminShellPage` (`Staff` 4 modul vs `Owner` 9 modul).
   - *Flutter Golden Tests* 5 layar kunci (`402×874 px`) & verifikasi manual E2E SMTP Sandbox (*Mailtrap*).

---

## 5. Rencana Pengujian *Strict TDD* (`flutter test`) & Verifikasi E2E

### Sub-PR 1 (`E1-S2b-1` Tests)
1. **Fixtures (`mobile/test/fixtures/auth_responses.dart`):** 100% sinkron [docs/api/openapi.json](../../docs/api/openapi.json).
2. **Unit Tests (`mobile/test/unit/`):**
   - `dio_error_mapper_test.dart`: tambah `401` (`AuthFailure`) & `403` (`ForbiddenFailure`), 7 tes lama tetap utuh.
   - `auth_models_test.dart`: validasi DTO, penolakan `role` ilegal & `is_active` non-bool, serta `AuthTokens.toString()` tidak memuat token mentah.
   - `auth_form_validator_test.dart`: paritas penuh dengan `AuthValidationRules.php` (nama trim & `\r`/`\n`, email trim max 191, password tidak di-trim 8–72, OTP 6 digit).
   - `auth_interceptor_test.dart`:
     - Bypass `/health` & 5 rute publik (termasuk path dengan `/api/v1` prefix & trailing `/`).
     - **Konkurensi *Single-Flight*:** 3 request paralel `401 TOKEN_EXPIRED` ➔ tepat **1×** `POST /auth/refresh`, semua sukses retry `200`.
     - **Guard `sessionEpoch`:** (a) request paralel `401 TOKEN_INVALID` pasca-`saveTokens()` (`changePassword`) TIDAK menghapus token baru; (b) *in-flight refresh* User A selesai setelah User B login TIDAK menimpa token User B; (c) request terlambat ketika `currentAccessToken != sentAccessToken` langsung retry tanpa double-refresh; (d) `refresh_token` null/kosong langsung clear & notify tanpa hit jaringan.
     - **Token Dorman Mode `Guest` (`3A`):** saat `shouldAttachAuth()` bernilai `false`, interceptor tidak menyisipkan Bearer maupun me-refresh meski ada token di `TokenStorage`.
     - **Terminal `401`:** `ACCOUNT_INACTIVE`, `TOKEN_INVALID`, `REFRESH_TOKEN_REUSED`, & `UNAUTHORIZED` langsung clear & notify (bahkan pada request hasil retry).
   - `auth_repository_impl_test.dart`: `changePassword` timpa token (`4A`), **`logout()` (`A2`)** saat JWT aktif (1× logout), saat JWT expired `401 TOKEN_EXPIRED` (refresh 1× lalu revoke token **baru**!), dan `finally { clearTokens(); }` saat offline.
3. **BLoC/Cubit & Widget Tests (`mobile/test/bloc/` & `widget/`):**
   - `auth_session_cubit_test.dart`: seluruh transisi `bootstrap()`/`retryBootstrap()` termasuk `429 RateLimitFailure` ➔ `AuthSessionGuest(isOffline: true)` (token aman!), `SessionExpiryNotifier` ➔ `notice` + `clearNotice()`, & `logout()`.
   - `login_cubit_test.dart`, `register_cubit_test.dart`, `password_reset_cubits_test.dart` (`503` SMTP, countdown TTL 10 menit / cooldown 60 detik, & `resendOtp()`), `change_password_cubit_test.dart` (`422 current_password`), & `auth_pages_test.dart` (5 state wajib, *double-submit lock*, `autocorrect: false` password, tombol `←` tunggal kembali ke `/home` saat `!canPop()`, & tampilan timer mundur OTP).

### Sub-PR 2 (`E1-S2b-2` Tests & E2E Mailtrap)
1. `redirect_sanitizer_test.dart`: lolos whitelist Etalase, tolak `/admin`, `/admin/owner/staff`, `https://evil.com`, `//evil.com`, `/login`.
2. `shell_navigation_test.dart`: rute `/` ➔ `/splash`, `errorBuilder`, *Inline `GuestPromptView`*, `/cart` ➔ `/login?redirect=%2Fcart` ➔ login `Customer` kembali ke `/cart`, root `ScaffoldMessenger` menampilkan & menghapus `notice`, `Staff` hanya melihat 4 modul & ditolak dari `/admin/owner/staff`, `Owner` melihat 9 modul.
3. `auth_and_shell_golden_test.dart`: *Flutter Golden Tests* 5 layar kunci (`402×874 px`, `loadAppFontsForGolden()` + `configureGoldenViewport()`).
4. **Verifikasi Manual E2E SMTP Sandbox (*Mailtrap*):** Mengaktifkan `MAIL_DRIVER=smtp` + kredensial Mailtrap Sandbox di `backend/.env` lokal, menguji *Lupa Kata Sandi* dari Flutter, menerima OTP asli di kotak masuk Mailtrap, dan menuntaskan reset sandi.

### Perintah Verifikasi
```powershell
# 1. Static Analysis (0 error & 0 warning)
cd mobile; flutter analyze

# 2. Seluruh Suite Unit, BLoC, Widget, & Golden Tests
cd mobile; flutter test

# 3. Compile Sanity Check (Build Debug)
cd mobile; flutter build apk --debug
```

---

## 6. Sisi Gelap & Biaya Laten (*Hidden Cost Disclosure*)
1. **Dependensi `flutter_secure_storage` & `android:allowBackup="false"`:** Menambah ukuran binary minor dan mematikan Auto-Backup Android; sebagai gantinya token 100% kebal kebocoran via backup & diperkuat *self-healing* `PlatformException` di seluruh operasi (`read`/`save`/`clear`).
2. **Biaya 2 Round-Trip pada Logout dengan JWT Kedaluwarsa (`A2`):** Jika user menekan `Keluar` setelah `access_token` > 15 menit, `AuthRepositoryImpl.logout()` melakukan 1× refresh lalu 1× revoke dengan token baru (~200–400 ms ekstra di jaringan seluler) demi menjamin 0 *refresh token* aktif tertinggal di MySQL.
3. **Koordinasi 2 Sub-PR Berurutan (`B2`):** Memerlukan 2 siklus `/review` + merge (`E1-S2b-1` ➔ `E1-S2b-2`), namun secara signifikan mempercepat review rekan tim (~25–30 berkas/PR alih-alih ~59 berkas sekaligus) dan mengurangi risiko konflik saat tim mulai menyentuh `app_router.dart`.
