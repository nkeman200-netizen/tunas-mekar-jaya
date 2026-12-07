# [TECH SPEC] [FEAT] Issue #30: Mobile Flutter Midtrans Snap Sandbox & Layar Status Pembayaran (`E2-S5b`)

> *Diperbarui setelah Adversarial Plan Review (menutup 4 CRITICAL C1–C4, 6 MAJOR M1–M6, dan 3 MINOR m1–m3).*

- **Target GitHub Issue:** #30
- **Branch Terkait:** `feature/issue-30-mobile-midtrans-snap-payment`
- **Traceability (`PRD.md`):** `[Covers: FR-16, FR-17, RULE-2, RULE-5, RULE-6, RULE-15, DEC-2, DEC-12, DEC-18]`
- **Arsip Permanen:** `docs/specs/issue-30-feat-mobile-midtrans-snap-payment.md`

## 1. Keputusan Arsitektur (Otonom — Saran Mentor)
1. **Keamanan 2-Lapis In-App Midtrans Snap (`webview_flutter` + `SnapWebViewWidgetBuilder`):**
   - Menambahkan `webview_flutter` ke `mobile/pubspec.yaml`. `PaymentSnapPage` menerima `SnapWebViewWidgetBuilder?` opsional agar di produksi memakai `WebViewWidget` + `NavigationDelegate`, sementara Widget/Golden Test memakai builder uji tanpa `MissingPluginException`.
   - **Lapisan 1 (`isAllowedInitialSnapUri(Uri)`):** Sebelum memuat WebView, URL awal wajib `scheme == 'https'` dengan host `midtrans.com` atau `*.midtrans.com` (termasuk `app.sandbox.midtrans.com`). Jika tidak valid, tampilkan state error ramah tanpa memuat WebView.
   - **Lapisan 2 (`NavigationDelegate.onNavigationRequest`):**
     - **Callback Selesai:** Jika URL memiliki query `order_id=` bersama `status_code=`/`transaction_status=`, atau path berakhir `/finish`, `/unfinish`, `/error` pada non-Midtrans callback URL $\rightarrow$ `NavigationDecision.prevent` dan tutup `PaymentSnapPage` dengan `Navigator.pop(context, true)` untuk memicu `syncPaymentStatus()`.
     - **Deep-Link E-Wallet:** Jika skema URL adalah `gojek`, `shopeeid`, `dana`, `ovo`, atau `linkaja` $\rightarrow$ `NavigationDecision.prevent` dan delegasikan ke `UrlLauncherService` (eksternal); jika skema `intent`, cegah (`prevent`) dan ekstrak `S.browser_fallback_url` aman (https) bila ada.
     - **Navigasi Sah Lainnya:** Izinkan `https` (untuk 3DS bank / simulator VA/QRIS) dan `about:blank`; tolak tegas `http`, `file`, `javascript`, dan `data`.
   - Saat user mengetuk tombol Tutup/Kembali (`IconButton` dengan `BoxConstraints(minWidth: 48, minHeight: 48)`) atau kembali dari aplikasi e-wallet (`AppLifecycleState.resumed` ketika `status == 'pending_payment'` & tidak sedang sync), sistem memicu `syncPaymentStatus()`.
2. **Alur Otomatis Pasca-Checkout & Anti Double-Launch (`OrderPaymentArgs`):**
   - Route `AppRoutes.orderCreated` & widget `OrderCreatedPage` tetap dipertahankan demi kompatibilitas `cart_checkout_pages_test.dart`, sedangkan `CheckoutPage.onOrderCreated(order)` di `AppRouter` mengarahkan ke:
     `context.go(AppRoutes.orderPaymentPath(order.id), extra: OrderPaymentArgs(initialOrder: order, autoOpenSnap: true))`
   - Deep-link ke `/orders/:id/payment` tanpa `autoOpenSnap: true` default-nya `autoOpenSnap = false` (membuka layar status tanpa langsung melompat ke WebView).
   - `PaymentStatusCubit` menyimpan flag `_autoOpenConsumed = false` sehingga `autoOpenSnap` hanya memanggil `openPayment()` **1 kali** apabila `order.status == 'pending_payment'` dan `(paymentStatus == 'unpaid' || paymentStatus == 'failed')`.
   - `PaymentStatusPage` menggunakan `BlocListener` dengan `listenWhen: (prev, curr) => prev.snapLaunchNonce != curr.snapLaunchNonce && curr.snapLaunchNonce > 0` serta guard lokal `_isSnapOpen` agar `PaymentSnapPage` tidak pernah terbuka ganda.
3. **Timer Countdown 1 Jam Deterministik (`60:00`) & Bounded Backoff Retry:**
   - Format `MM:SS` wajib memakai **total menit**: `remaining.inMinutes.toString().padLeft(2, '0')` + `:` + `(remaining.inSeconds % 60).toString().padLeft(2, '0')` sehingga 3600 detik tampil `60:00` (bukan `00:00`).
   - Seluruh parsing `expiresAt` dan `clock()` dipaksa `.toUtc()`.
   - Teks countdown wajib menggunakan `AppTypography.pageHeading` / `price` dengan `fontFeatures: const [FontFeature.tabularFigures()]`.
   - Jika countdown menyentuh `0` saat `status == 'pending_payment'`, timer tick dihentikan dan Cubit memanggil `getOrderDetail()` dengan **Bounded Backoff Retry** maksimal 2 kali (jeda 3 detik jika jam perangkat mendahului server), lalu berhenti total agar tidak terjadi *infinite polling loop* dan menampilkan tombol `Periksa Status Pembayaran`.
   - Seluruh timer (`_countdownTimer`, `_expiryRetryTimer`) wajib dibatalkan di `close()` maupun saat state menjadi terminal (`paid`/`cancelled`/`expired`).
4. **Penanganan `409 Conflict` & Recovery Loop `Ubah Metode` (`FR-17`):**
   - Bila `createOrGetSnapToken()` gagal dengan `statusCode == 409` (`ORDER_PAYMENT_EXPIRED` / `ORDER_NOT_PAYABLE`), Cubit langsung memanggil `getOrderDetail()` agar UI otomatis berpindah ke `Pembayaran Berhasil` atau `Waktu Pembayaran Habis`.
   - Bila `syncPaymentStatus()` menghasilkan `status == 'pending_payment'` dan `paymentStatus == 'failed'` (`deny`), layar Gagal menampilkan sisa countdown + CTA **`Ubah Metode Pembayaran`** yang memanggil `createOrGetSnapToken()` untuk mendapatkan `snapRedirectUrl` attempt baru (`-R2`, dst.) dan langsung membuka Snap tanpa checkout ulang.
5. **DI Opsional, GoRouter Guard, & `OrderSummary` Sinkron:**
   - `OrderSummary` & `OrderSummaryModel` diperluas dengan field opsional `midtransOrderId`, `paymentAttempt`, `paidAt`, `cancelledAt`, & `cancellationReason` (100% backward-compatible).
   - `PaymentRepository?` opsional pada `TunasMekarJayaApp` & `AppRouter.create` (diisi oleh `AppAuthDependencies.create()`), dengan fallback `_SecondaryCustomerPage` aman bila `paymentRepository == null`.
   - `_isCustomerProtectedPath` menambahkan `location.startsWith('${AppRoutes.orders}/')` (menjaga `/orders` tetap menampilkan `GuestPromptView` untuk `Guest` sesuai `shell_navigation_test.dart`), dan `redirect_sanitizer.dart` menambahkan whitelist `RegExp(r'^/orders/[1-9]\d*/payment$')`. Route top-level `/orders/:id/payment` memvalidasi `int.tryParse(id) > 0` (selain itu tampil `_NotFoundPage`).

## 2. Kontrak Data & Repository (`features/payment/`)
- `PaymentRemoteDatasource` (Dio `baseUrl` sudah `/api/v1`):
  - `getOrderDetail(int orderId)` $\rightarrow$ `GET /orders/$orderId` (`OrderSummary`)
  - `createOrGetSnapToken(int orderId)` $\rightarrow$ `POST /orders/$orderId/payment-token` (`PaymentTokenResult { order, reused, midtransOrderId, paymentAttempt }`)
  - `syncPaymentStatus(int orderId)` $\rightarrow$ `POST /orders/$orderId/payment-status/sync` (`PaymentSyncResult { order, gatewaySynced }`)
- `PaymentRepository` membungkus hasil ke `ApiResult<T>` via `mapDioException`.

## 3. Matriks UI State & RBAC (`DESIGN.md` & `402×874`)
- **Aktor Sah:** Hanya `Customer` pemilik order (`Guest` $\rightarrow$ redirect `/login`, `Staff`/`Owner` $\rightarrow$ guard `/admin`).
- **5 State Wajib:**
  1. `Loading`: `CircularProgressIndicator` + teks status ramah.
  2. `Waiting` (`pending_payment` + `unpaid`): Kartu countdown `MM:SS` (`tabularFigures()`), rincian `orderCode`, `totalAmount` (`tabularFigures()`), metode kirim/ambil, `paymentType`, CTA primer `#000000` `Bayar via Midtrans Snap`, CTA sekunder `Periksa Status Pembayaran` (terkunci saat `isBusy`).
  3. `Success` (`paid` + non-`cancelled`): Ikon `AppColors.stateSuccess`, `"Pembayaran Berhasil"`, `orderCode`, `totalAmount` (`tabularFigures()`), `paymentType`, CTA `Lihat Pesanan Saya` (`/orders`), CTA `Kembali ke Beranda` (`/home`).
  4. `Failed / Expired` (`failed` atau `cancelled`):
     - `failed` (`pending_payment` + `remaining > 0`): Ikon `AppColors.stateDanger`, countdown tersisa, pesan gagal jelas, CTA `Ubah Metode Pembayaran` + CTA sekunder `Periksa Status Pembayaran`.
     - `cancelled` (`expired`/`cancelled`/late payment): Ikon `AppColors.stateWarning`/`stateDanger`, pesan stok kembali (atau badge info `Menunggu Refund` bila `refundStatus == 'pending'`), CTA `Lihat Katalog` (`/explore`) + `Kembali ke Beranda` (`/home`).
  5. `Error` (gagal memuat order awal): Pesan ramah + tombol `Coba Lagi`.
- **Anti-Overflow & Zero AI-Slop:** Seluruh body memakai `Column -> Expanded(child: ListView(...))` + `bottomNavigationBar: SafeArea(...)`, nilai detail memakai `Expanded`, token warna murni `AppColors` (`stateDanger`, `stateSuccess`, `stateWarning`, `surfaceBotanicalTint`, `borderSubtle`, `inkPrimary`, `inkSecondary`, `primaryCta`), touch target `>= 44 px` (AppBar `48×48`), & nol emoji dekoratif.

## 4. Peta Berkas Terdampak (Blast Radius)
- **Berkas Baru:**
  - `mobile/lib/features/payment/domain/payment_entities.dart`
  - `mobile/lib/features/payment/domain/payment_repository.dart`
  - `mobile/lib/features/payment/data/payment_remote_datasource.dart`
  - `mobile/lib/features/payment/data/payment_repository_impl.dart`
  - `mobile/lib/features/payment/presentation/cubit/payment_status_state.dart`
  - `mobile/lib/features/payment/presentation/cubit/payment_status_cubit.dart`
  - `mobile/lib/features/payment/presentation/pages/payment_status_page.dart`
  - `mobile/lib/features/payment/presentation/pages/payment_snap_page.dart`
  - `mobile/test/unit/payment_models_and_cubit_test.dart`
  - `mobile/test/widget/payment_status_pages_test.dart`
  - `mobile/test/golden/payment_status_golden_test.dart` (+ PNG `payment_waiting.png`, `payment_success.png`, `payment_failed.png`)
- **Berkas Eksisting Dimodifikasi:**
  - `mobile/pubspec.yaml` (`webview_flutter`) & `mobile/pubspec.lock`
  - `mobile/lib/features/cart_checkout/domain/cart_checkout_entities.dart` & `data/cart_checkout_models.dart`
  - `mobile/lib/features/cart_checkout/presentation/pages/order_created_page.dart` (opsional `onPayNow`)
  - `mobile/lib/core/router/app_routes.dart`, `app_router.dart`, `redirect_sanitizer.dart`
  - `mobile/lib/app.dart`

## 5. Rencana Implementasi Bottom-Up (`Strict TDD`)
1. **Red Phase (`/tdd`):** Tulis `payment_models_and_cubit_test.dart` (model baru, repo, `PaymentStatusCubit` dengan fake clock countdown `60:00` -> `00:00` + bounded backoff, `409` fallback reload, `deny` -> `Ubah Metode`, `autoOpenSnap` 1x) + `payment_status_pages_test.dart` (URL sanitizer Snap, 3 layar status, & GoRouter guard `/orders/:id/payment`) + `payment_status_golden_test.dart`. Jalankan `flutter test` -> pastikan gagal (**Red**).
2. **Green Phase (`/execute`):** Pasang `webview_flutter`, perluas `OrderSummary`/`OrderModel`, bangun `features/payment/`, sambungkan di `app.dart`, `app_routes.dart`, `app_router.dart`, `redirect_sanitizer.dart`.
3. **Quality Gate & Adversarial Review (`/review`):** `flutter analyze`, `flutter test` (+ golden PNG `read_file`), `flutter build apk --debug --android-skip-build-dependency-validation`, `classify_blast_radius.py`, & Adversarial Code Review 3-lensa.

## 🖼️ Prototype Manifest (Penpot — Batch 3)
- **Page Penpot:** `v2 — Customer App` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` (Audit PNG via `penpot/export_shape` + inspeksi fisik `read_file`)
- **Daftar Board & Wiring (`0 missing`):**
  - `B3-03 — Pesanan Dibuat (Menunggu Pembayaran)` (`24e0a147-b533-80e0-8009-0f6ea9ca64f2`): countdown `00 : 58 : 14`, `Bayar via Midtrans Snap` -> `B3-04`, `Periksa Status Pembayaran` -> `B3-05a`.
  - `B3-04 — Pembayaran Midtrans Snap (Sandbox)` (`24e0a147-b533-80e0-8009-0f6ed0b12627`): WebView HTTPS `app.sandbox.midtrans.com`, kanal VA/QRIS/Kartu + tombol `[PROTOTYPE-ONLY]` `Simulasi Lunas` -> `B3-05a` & `Simulasi Gagal` -> `B3-05b`.
  - `B3-05a — Status Pembayaran (Lunas)` (`24e0a147-b533-80e0-8009-0f6ee21b90da`): hero sukses, bukti BCA VA, tombol `Lihat Pesanan Saya` -> `08c` & `Kembali ke Beranda` -> `08a`.
  - `B3-05b — Status Pembayaran (Gagal & Ubah Metode)` (`24e0a147-b533-80e0-8009-0f6f18eb0e69`): hero ditolak, sisa waktu pesanan, tombol `Ubah Metode Pembayaran` -> `B3-04` (tanpa checkout ulang) & `Periksa Status Pembayaran` -> `B3-05a`.

