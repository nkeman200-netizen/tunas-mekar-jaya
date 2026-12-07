---
trigger: model_decision
description: "Load whenever designing features, modifying core/database/auth/API/state architecture, checking system actors or third-party integrations, or recording Architecture Decision Records (ADR) for Tunas Mekar Jaya."
---
<!-- forge_meta: version="3.0.0" forged_at="2026-12-01" project="Tunas Mekar Jaya" updated_at="2026-12-01" -->
# ARCHITECTURE BLUEPRINT: Tunas Mekar Jaya

> Dokumen ini memetakan rancangan makro sistem. Seluruh tiket dan fitur yang digarap melalui `/feature-spec` wajib berkiblat pada fondasi arsitektur di dokumen ini.

## 1. Peta Aktor & Peran (Role-Based Access)
Sistem **Tunas Mekar Jaya** menegakkan isolasi otorisasi berbasis peran (*RBAC*) secara ketat di Backend CodeIgniter 4 dan merender antarmuka adaptif pada satu aplikasi Flutter untuk **5 Aktor Resmi**:
1. **`Guest` (Pengunjung Belum Login):** Akses baca publik ke Beranda, Eksplorasi/Pencarian/Filter/Sortir, Detail Produk, daftar Ulasan, & Bantuan FAQ/WhatsApp. Setiap aksi transaksional (*Tambah ke Keranjang*, *Beli Sekarang*, *Favorit*, *Checkout*, *Pesanan*) diarahkan ke gerbang autentikasi.
2. **`Customer` (Pembeli Terdaftar):** Seluruh akses `Guest` **+** Profil, Buku Alamat (hierarki wilayah + *handling notes*), Favorit, Keranjang (*Checkbox* parsial), Checkout 1 layar, pembayaran Midtrans Snap Sandbox, *Pesanan Saya* bertab status, batal instan (`Belum Bayar`), pengajuan batal (`Diproses`), *Beli Lagi*, serta tulis Ulasan + maks. 3 foto (`Selesai`).
3. **`Staff` (Karyawan Operasional — Mode Admin Flutter):** Dashboard Operasional (pesanan harian & stok menipis), CRUD Katalog & Stok tanaman (*Soft Delete* arsip + penanda `butuh_kemasan_protektif`), kelola Pesanan Masuk (ubah status & input nomor resi), serta baca daftar Ulasan.
4. **`Owner` (Super Admin — Mode Admin Flutter):** Seluruh akses `Staff` **+** hak sensitif eksklusif: kelola akun `Staff`, Pengaturan Toko (*origin* ongkir RajaOngkir & tarif Biaya Kemasan Protektif), **Persetujuan Final Pembatalan & Update Status Refund**, CRUD Voucher Diskon (*non-stackable*), moderasi **Sembunyikan Ulasan**, serta Laporan Ringkas Penjualan.
5. **`System` (Otomasi Backend):** Penguncian stok (*Database Transaction + Row Locking*) saat Checkout, verifikasi **Webhook Midtrans** ber-signature SHA-512, **Auto-Cancel** pesanan melewati batas waktu seragam **1 jam** beserta pengembalian stok, agregasi rating/kuota voucher, dan pengiriman notifikasi FCM.

## 2. Desain Sistem & Infrastruktur
- **Pendekatan Arsitektur:** **Modular Monolith REST API** di `backend/` (**CodeIgniter 4** murni JSON tanpa HTML Views) berpasangan dengan **Feature-First Clean Architecture** di `mobile/` (**Flutter Dart** dengan **`BLoC / Cubit`** `flutter_bloc` + `bloc_test`, `Dio`, `GoRouter`, `flutter_secure_storage`, dan `mocktail`): `backend/app/Config/Routes.php` ➔ `Filters/` (`AuthFilter`, `RoleFilter`, `RateLimitFilter`) ➔ `Controllers/Api/V1/` (*Thin Controllers*) ➔ `Services/` (*Domain Logic & DB Transactions*) ➔ `Repositories/` & `Models/` (`SoftDeletes`) ➔ MySQL; serta `mobile/lib/core/` (tema `DESIGN.md`, `Dio` + JWT interceptor, `GoRouter` + role guard) ➔ `features/<feature>/data|domain|presentation/` (`BLoC/Cubit` & modular widgets).
- **Pola Komunikasi (FE/BE):** Pemisahan ketat Client–Server dalam satu **Monorepo** (`mobile/` + `backend/`). Seluruh kunci rahasia (Midtrans, RajaOngkir, FCM, JWT Secret), validasi RBAC, kalkulasi nominal (subtotal, ongkir, biaya kemasan per item `butuh_kemasan_protektif`, potongan 1 voucher), penguncian stok, dan verifikasi *Webhook* berjalan **100% di Backend CI4 (*Zero Client-Trust*)**. Kontrak JSON tunggal FE ↔ BE dikunci di **`docs/api/openapi.json`**.

## 3. Lapisan Keamanan & Autentikasi
- **Autentikasi JWT + Rotasi Token:** Menggunakan **`firebase/php-jwt`** di CodeIgniter 4 dilengkapi tabel **`refresh_tokens`** untuk rotasi aman dan pencabutan sesi instan (*logout* atau penonaktifan akun `Staff` oleh `Owner`). Password disimpan dengan *hashing* kuat (`PASSWORD_ARGON2ID`/`PASSWORD_BCRYPT`), sedangkan token di Flutter disimpan terenkripsi via **`flutter_secure_storage`**.
- **Otorisasi Berlapis (RBAC):** Setiap endpoint `/api/v1/*` dilindungi `AuthFilter` & `RoleFilter` CI4 serta validasi kepemilikan sumber daya di Service Layer (anti-IDOR; `Staff` mendapat `403 Forbidden` pada endpoint eksklusif `Owner`).
- **Integritas Transaksi & Pihak Ketiga:** Endpoint **Webhook Midtrans** wajib memverifikasi **`SHA-512 signature_key`** + *idempotency guard*. Mutasi lintas tabel wajib dibungkus **`$db->transStart()`/`$db->transComplete()`** + `SELECT ... FOR UPDATE`. Seluruh input divalidasi CI4 Validation Rules, `$allowedFields` anti mass-assignment, *rate limiting*, serta validasi MIME & batas unggah ulasan (maks. 3 foto @2 MB).

## 4. Penanganan Celah Bisnis & Edge Cases
Seluruh resolusi celah bisnis telah disahkan dengan **0 pertanyaan terbuka** (`RULE-1` s.d. `RULE-15`, `DEC-1` s.d. `DEC-22` di `PRD.md`): *Single-Store* rasa marketplace; 1 pintu **Midtrans Snap Sandbox** (*walk-in* tunai outlet di luar sistem; **COD kurir dihapus total**); Checkout 1 layar terpadu ala Shopee + 4 tab Bottom Nav + Splash otomatis & `Guest` + Eksplorasi/Search+Sort menyatu + Keranjang *Checkbox* & *Beli Sekarang* + *Pesanan Saya* 1 layar bertab + tanpa layar pilih metode ganda sebelum Snap; penguncian stok saat Checkout & *Auto-Cancel* **1 jam**; Biaya Kemasan Protektif per item `butuh_kemasan_protektif = true` (Ekspedisi saja); pembatalan bertingkat (instan saat `Belum Bayar`, persetujuan `Owner` saat `Diproses`) & Refund via Dashboard PG (`Menunggu Refund → Refund Selesai`) tanpa dompet internal; Bantuan via FAQ + WhatsApp; hapus produk ***Soft Delete***; ulasan khusus pesanan `Selesai` (maks. 3 foto @2 MB + kompresi Flutter + tombol *Sembunyikan* oleh `Owner`); Voucher *non-stackable* (maks. 1/checkout); **RajaOngkir Komerce API V2** tingkat Kecamatan + *caching* wilayah MySQL CI4. *Dark Mode*, Multi-Bahasa, retur *in-app*, COD, & POS *walk-in* sadar ditunda ke v2.

*(Catatan Sumber Kebenaran Bisnis: Rincian lengkap aturan bisnis `RULE-N`, kamus istilah `Glossary`, `User Journeys (UJ-N)`, batas `Non-Goals`, dan log revisi bisnis `BDR` hidup di berkas **`PRD.md`** di root proyek—dokumen ini fokus pada arsitektur teknis & ADR.)*

## 5. Integrasi Eksternal & Layanan Pihak Ketiga
- **Database Utama:** **MySQL / MariaDB** lokal (migrasi & seeder deterministik CI4; database uji terpisah `tunas_mekar_jaya_test`).
- **Midtrans Snap Sandbox:** Snap Token (`expiry` **1 jam**), tampilan Snap di Flutter, & HTTP *Webhook* otomatis ke CI4.
- **RajaOngkir Komerce API V2 (*Free Tier* ~100 hit/hari):** Hierarki **Provinsi → Kota → Kecamatan** + ongkir *real-time*; daftar wilayah **WAJIB di-*cache* di MySQL CI4**; *origin* diatur `Owner`.
- **Firebase Cloud Messaging (FCM):** Penyimpanan *device token* di MySQL + pemicu *Push Notification* dari CI4 dilengkapi *Notification Inbox*.
- **WhatsApp Toko (Deep Link):** Kanal eksternal dari Halaman Bantuan / FAQ.
- **6 Panca Indera MCP Aktif:** `Agent-LSP`, `MCP MySQL`, `MCP GitHub`, `Penpot MCP`, `Playwright MCP`, dan `Chrome DevTools MCP`.

## 6. Protokol Perubahan Arsitektur (Architecture Decision Records / ADR)
Dokumen ini bukan artefak statis mati. Jika dalam perjalanan pengembangan terjadi perubahan arsitektur fundamental (misal penggantian library/framework, perubahan pola state management, migrasi autentikasi, atau penambahan integrasi infrastruktur baru), tim dan AI **WAJIB** mencatatnya dalam bentuk ADR di bagian bawah dokumen ini.

AI dan Developer **DILARANG KERAS** merombak arsitektur sistem secara diam-diam tanpa mencatat riwayat keputusan ADR!

### Format Entri ADR:
Setiap keputusan arsitektur baru dicatat secara berurutan kronologis menggunakan format baku:

```markdown
### [ADR-YYYY-MM-DD]: <Judul Keputusan Singkat>
- **Status:** [Disahkan / Digantikan]
- **Konteks & Masalah:** <Mengapa perubahan ini diperlukan?>
- **Pilihan yang Dipertimbangkan:** <Daftar opsi yang dievaluasi beserta trade-off-nya>
- **Keputusan:** <Solusi yang dipilih dan disahkan oleh Tech Lead>
- **Konsekuensi & Dampak:** <Dampak positif, harga teknis/trade-off, dan area berkas yang terdampak>
```

<!-- ADR_LOG_START -->
<!-- Catatan: Entri ADR baru ditambahkan tepat di bawah baris ini oleh tim saat evolusi sistem berlangsung. -->
### [ADR-2026-12-07-I]: Aktivasi Push Notification FCM Native (`firebase_core` + `firebase_messaging`) dengan Kondisional Gradle & Abstraksi `PushMessagingClient`
- **Status:** Disahkan
- **Konteks & Masalah:** Menutup utang teknis sadar dari `ADR-2026-12-07-G`: `mobile/android/app/google-services.json` (`project_id: tunas-mekar-jaya`, `applicationId: id.tunasmekarjaya.tunas_mekar_jaya`) dan `backend/writable/secrets/firebase-service-account.json` kini telah tersedia. Push notification native Android 13+ harus aktif penuh (registrasi token, pop-up background, refresh & banner foreground, serta deep-link berbasis role saat notifikasi diklik) tanpa merusak 330+ tes Flutter maupun build di lingkungan tanpa file rahasia lokal.
- **Keputusan:**
  1. Memasang `firebase_core` & `firebase_messaging`, menambahkan `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>`, dan menerapkan plugin `com.google.gms.google-services` secara **kondisional** di `mobile/android/app/build.gradle.kts` (`if (file("google-services.json").exists())`).
  2. Membungkus `FirebaseMessaging` di balik interface `PushMessagingClient` + `FirebasePushTokenProvider` serta inisialisasi fail-safe `initializeFirebaseSafely()` di `main.dart` (otomatis fallback ke `NoopPushTokenProvider` pada desktop/test).
  3. Menangani `onForegroundMessage` (refresh `UnreadNotificationsCubit` + order refresh signal + `SnackBar` aksi `Lihat`) serta `onMessageOpenedApp` / `getInitialMessage` melalui `resolvePushMessageTargetRoute()` yang me-reuse whitelist role dari `resolveNotificationTargetRoute()`.
  4. Menambahkan `mobile/android/app/google-services.json` ke `.gitignore` (bersama `backend/writable/secrets/`).
- **Konsekuensi & Dampak:** Pop-up FCM native aktif penuh di APK Android (`id.tunasmekarjaya.tunas_mekar_jaya`), 100% unit/widget/golden tests bebas ketergantungan native channel, dan rahasia Firebase tetap terlindungi dari Git.

### [ADR-2026-12-07-H]: Kolom Cache Agregat `rating_avg`/`review_count`, Upload Foto Atomik Ulasan, Anti-Gap-Lock `reviews`, & Masking Pembeli Publik (`E3-S2a`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur Ulasan & Foto Testimoni (`E3-S2a`, Issue #47) membutuhkan agregasi rating produk real-time yang akurat meski ada moderasi *Sembunyikan* oleh `Owner`, batas ketat maks. 3 foto @2 MB per item (`RULE-13`, `DEC-21`), bebas file yatim saat transaksi ditolak, bebas kebocoran PII pembeli di etalase publik, serta bebas InnoDB Gap-Lock Deadlock (`1213`) saat dua pembeli mengulas bersamaan.
- **Keputusan:**
  1. Menambah kolom cache agregat `products.rating_avg` & `products.review_count` (di luar `$allowedFields`) yang dihitung ulang atomik di bawah `SELECT id FROM products WHERE id = ? FOR UPDATE` hanya dari `reviews WHERE is_hidden = 0`.
  2. Menggunakan endpoint tunggal `POST /api/v1/orders/{orderId}/items/{itemId}/review` (`multipart/form-data` maupun `application/json`) dengan reuse `LocalProductImageStorage` (`/uploads/reviews`) dan pembersihan seluruh `$storedUrls` bila validasi foto ke-2/3 atau transaksi DB gagal.
  3. Menghindari `FOR UPDATE` pada pre-check `reviews (UNIQUE order_item_id)` dan mengandalkan lock `orders` + tangkapan SQL `1062` (`409 REVIEW_ALREADY_EXISTS`), serta menyamarkan nama pembeli pada DTO etalase publik tanpa PII.
- **Konsekuensi & Dampak:** Nol deadlock pada concurrency submit ulasan, zero orphan file, rating etalase cepat tanpa agregasi `AVG()` penuh di setiap listing produk, serta seluruh loader `OrderDto` disatukan lewat `OrderQuerySupport::attachReviewsToItems()`.

### [ADR-2026-12-07-G]: `PushTokenProvider` Graceful Fallback, Badge Global `UnreadNotificationsCubit`, & Role-Scoped `/notifications` Guard (`E3-S1b`)
- **Status:** Disahkan
- **Konteks & Masalah:** Di repositori mobile `mobile/android/app/google-services.json` belum tersedia; memaksakan inisialisasi `Firebase.initializeApp()` tanpa config native akan membuat aplikasi crash saat startup di emulator maupun menghambat debug build. Selain itu, backend `E3-S1a` mengirim notifikasi `cancellation_requested` kepada `Owner`, padahal `AppRouter::_guardRedirect` sebelumnya mengalihkan seluruh non-`/admin` dari user `Admin` balik ke `/admin`.
- **Pilihan yang Dipertimbangkan:**
  1. Memasang dependency `firebase_messaging` + `firebase_core` tanpa `google-services.json` vs membuat abstraksi `PushTokenProvider` (`NoopPushTokenProvider` fallback aman + sinkronisasi `DeviceTokenSyncCoordinator` saat login/refresh/before-logout) serta refresh *unread count* saat auth change & app resume.
  2. Membuka rute `/notifications` untuk `Customer`, `Staff`, & `Owner` dengan `resolveNotificationTargetRoute()` whitelist berbasis role vs memisahkan halaman Inbox khusus Admin.
- **Keputusan:** Memilih opsi (1b) dan (2a): `PushTokenProvider` + `DeviceTokenSyncCoordinator` (non-blocking sebelum logout via callback `onBeforeLogout` di `AuthSessionCubit`), `UnreadNotificationsCubit` opsional di `CustomerShellPage` & `AdminShellPage`, serta whitelist rute `/notifications` untuk semua user terautentikasi disertai sanitasi navigasi deep-link berbasis role (`Staff` diblokir dari `/admin/owner/cancellations`).
- **Konsekuensi & Dampak:**
  - *Positif:* Aplikasi & APK debug berjalan 100% stabil tanpa `google-services.json`, Inbox & badge lonceng bekerja *end-to-end* untuk `Customer` maupun `Owner`, dan `flutter test` bebas dari ketergantungan native Firebase channel.
  - *Utang Teknis Sadar (Handoff `E3-S5` `/ship`):* Pemasangan plugin `firebase_messaging` + `google-services.json` asli dilakukan sekali saat packaging rilis bila Firebase Android project sudah dipasangkan ke `mobile/android/app/`.

### [ADR-2026-12-07-F]: `FcmGatewayInterface` (HTTP v1 + `NullFcmGateway` Fail-Closed), Deduplikasi Inbox `INSERT IGNORE`, & Batas 10 Token Aktif (`E3-S1a`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur Push Notification FCM & Kotak Masuk Notifikasi (`E3-S1a`, Issue #43) harus mengirim notifikasi *real-time* pasca transisi status order tanpa memblokir atau menggagalkan transaksi database/webhook Midtrans, mencegah *fan-out DoS* dari registrasi ribuan token palsu, mencegah duplikasi notifikasi saat webhook & sync tiba bersamaan, serta mencegah kebocoran notifikasi pasca pencabutan sesi atau perpindahan akun di perangkat yang sama.
- **Pilihan yang Dipertimbangkan:**
  1. Memanggil HTTP FCM di dalam transaksi DB `FOR UPDATE` vs dispatch *post-commit* (`transCommit()`) yang dibungkus `try/catch` dengan `INSERT IGNORE` + `affectedRows === 1` pada tabel `notifications (UNIQUE user_id, event_key)`.
  2. Mengizinkan jumlah token aktif tak terbatas per user vs membatasi maks. **10 token aktif** per `user_id`, *ownership re-assignment* per `token_hash` (`sha256` `UNIQUE`), dan penonaktifan otomatis saat pencabutan sesi (`AuthService`, `AdminStaffService`, `PasswordResetService`) maupun error `UNREGISTERED`/`INVALID_ARGUMENT`.
- **Keputusan:** Memilih opsi (1b) dan (2b): `FcmGatewayInterface` (`FirebaseFcmHttpV1Gateway` dengan OAuth2 JWT `RS256` hardcoded `https://oauth2.googleapis.com/token`, timeout ketat, & cast string pada payload `data`, plus `NullFcmGateway` khusus non-production fail-closed di `production`), dispatch post-commit non-blocking, `INSERT IGNORE` deduplikasi sebelum push, kuota 10 token aktif per user, serta *session revocation cascade* ke `fcm_tokens`.
- **Konsekuensi & Dampak:**
  - *Positif:* Zero lock contention pada `orders`/`products`, 0% duplikasi notifikasi webhook+sync, aman dari SSRF/DoS fan-out/kebocoran akun, serta 100% deterministik pada PHPUnit tanpa panggilan HTTP keluar.
  - *Harga Teknis:* Menambah tabel `fcm_tokens` & `notifications` serta parameter konstruktor opsional `?NotificationService $notificationService = null` di akhir konstruktor 4 service order agar tetap backward compatible.

### [ADR-2026-12-07-E]: Normalisasi Alasan UTF-8 Runes, Race Guard Mutasi Tab `OwnerCancellationsCubit`, & Layout CTA Anti-Overflow (`E2-S8b`)
- **Status:** Disahkan
- **Konteks & Masalah:** Implementasi mobile `E2-S8b` (Issue #41) harus menyelaraskan validasi alasan pembatalan (`5..255` karakter UTF-8 setelah strip karakter kontrol) dengan backend `E2-S8a`, mencegah tab-switch race saat mutasi `approve`/`reject`/`refund` atau `cancelOrder` sedang berjalan, dan menjaga layout `402 × 874 px` bebas `BoxConstraints` error maupun overflow di bawah `AppTheme.light`.
- **Keputusan:**
  1. Normalisasi alasan di `order_list_utils.dart` (`normalizeCancellationReason` + `.runes.length` `5..255`) dan helper tunggal `promptCustomerCancellationReason()` untuk `CustomerOrdersPage` & `CustomerOrderDetailPage`.
  2. Menambahkan `originSeq` & `originTab` guard pada `OwnerCancellationsCubit._runDecision()` dan `CustomerOrdersCubit.cancelOrder()` agar mutasi yang selesai setelah pengguna berpindah tab tidak mencemari daftar tab aktif, serta auto-refresh saat `409 ORDER_PAYMENT_EXPIRED`.
  3. Memisahkan baris tombol aksi `pending_payment` di `CustomerOrderCard` dan menyusun tombol `Setujui & Pulihkan Stok` + `Tolak Ajuan` secara vertikal di `OwnerCancellationCard`, dengan `minimumSize: Size(88, 44)` pada semua `AlertDialog.actions`.
- **Konsekuensi & Dampak:** Sinkron 100% dengan `OrderCancellationService.php`, bebas race condition antar-tab, serta `0` overflow pada viewport `402 px`.

### [ADR-2026-12-07-D]: Pembatalan Bertingkat (`409 ORDER_PAYMENT_EXPIRED`), Idempotensi `restoreLockedOrderStock`, Anti-TOCTOU, & Isolasi RBAC `Owner` (`E2-S8a`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur pembatalan bertingkat (`E2-S8a`, Issue #38) mempertemukan beberapa transaksi sensitif: pelanggan membatalkan pesanan `pending_payment` tepat saat/setelah batas 1 jam (`expires_at`), webhook Midtrans melunasi atau me-refund pesanan berdekatan dengan aksi `cancel`/`approve`, serta pemisahan wewenang keras antara `Staff` dan `Owner` (`RULE-7`, `RULE-8`, `RULE-11`).
- **Pilihan yang Dipertimbangkan:**
  1. *Saat `pending_payment` sudah melewati `expires_at` dan Customer memanggil `POST /orders/{id}/cancel`:* Menjalankan batal manual (`payment_status = 'cancelled'`) atau mengembalikan `200`, vs melakukan commit atomik expire (`payment_status = 'expired'` + pemulihan stok 1x) lalu mengembalikan `409 ORDER_PAYMENT_EXPIRED`.
  2. *Duplikasi Logika Stok & Parser JSON:* Menduplikasi loop pengembalian stok di `OrderCancellationService` dan helper parser JSON di domain `OrderQuerySupport`, vs mengekstrak `OrderPaymentService::restoreLockedOrderStock()` serta `HttpRequestSupport`.
  3. *Validasi `reason` & Penolakan Owner:* Mengevaluasi wajib-isi `reason` sebelum lock DB dan menghapus `cancellation_reason` saat `reject`, vs mengevaluasi wajib-isi di dalam `FOR UPDATE` (anti-TOCTOU) serta mempertahankan `cancellation_reason`/`cancellation_requested_at` sebagai audit trail (yang di-reset `reviewed_by/at`-nya saat pengajuan ulang).
- **Keputusan:** Memilih opsi (1b), (2b), dan (3b): commit expire + `409 ORDER_PAYMENT_EXPIRED`, helper publik `OrderPaymentService::restoreLockedOrderStock()`, `HttpRequestSupport` (`decodeJsonObjectBody`, `parsePositiveId`), guard status di dalam `FOR UPDATE`, perlindungan `refund_status = $locked['refund_status'] ?? 'pending'`, serta filter eksklusif `['auth', 'role:owner', ...]` pada `/api/v1/admin/owner/cancellations*`.
- **Konsekuensi & Dampak:**
  - *Positif:* Konsisten dengan `OrderPaymentService::createOrGetPaymentToken` (`RULE-6`), nol double-restock atau downgrade `refund_status`, bebas TOCTOU, zero code duplication antara `ApiControllerSecurityTrait` dan `AdminJsonRequestTrait`, serta isolasi mutlak wewenang `Owner`.
  - *Harga Teknis:* Client Flutter pada `E2-S8b` perlu menangani respons `409 ORDER_PAYMENT_EXPIRED` saat tombol batal ditekan pada pesanan kedaluwarsa dengan menyegarkan tampilan status pesanan.

### [ADR-2026-12-07-C]: Lock Hierarchy `users -> cart_items`, Bounded Lazy Expiry Sweep (`50`), `OrderQuerySupport`, & Masking `snap_token` (`E2-S7a`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur *Pesanan Saya* & *Kelola Pesanan Admin* (`E2-S7a`) memperkenalkan operasi *Beli Lagi* (`POST /orders/{id}/buy-again`), daftar terpaginasi dengan lazy auto-cancel (`GET /orders`, `GET /admin/orders`), dan ringkasan pelanggan pada `OrderDto`. Operasi paralel antara `buyAgain()` dan `CartService::addItem()` berisiko memicu deadlock gap-lock di `cart_items`, sementara sweep kedaluwarsa tak terbatas pada `GET /admin/orders` berisiko memicu lonjakan latensi, dan eksposur `snap_token` di luar status `pending_payment` atau di panel Admin melanggar minimasi data.
- **Pilihan yang Dipertimbangkan:**
  1. *Concurrency `buyAgain()` vs `CartService`:* Mengunci `products`/`categories` dengan `FOR UPDATE` di `buyAgain()` + retry deadlock vs menyeragamkan mutex `SELECT id FROM users WHERE id = ? FOR UPDATE` sebelum `cart_items` serta melepas `FOR UPDATE` pada pembacaan katalog di `buyAgain()`.
  2. *Lazy Expiry pada Listing:* Menyapu seluruh order expired secara sinkron di `GET /admin/orders` vs *bounded sweep* maksimal `50` order + isolasi `try/catch` per-order (disertai cron CLI `orders:auto-cancel` untuk backlog besar).
  3. *Duplikasi & Minimasi Data DTO:* Menduplikasi logika filter/paginasi dan mempertahankan `snap_token` di semua status vs ekstraksi `OrderQuerySupport`, `ratelimit` pada listing, serta masking `snap_token`/`snap_redirect_url` menjadi `null` saat `status !== 'pending_payment'` atau saat dipanggil oleh Admin.
- **Keputusan:** Memilih opsi (1b), (2b), dan (3b): mutex seragam `users -> cart_items`, baca katalog non-locking pada `buyAgain()`, bounded lazy sweep (`50` Admin / `100` Customer dengan `try/catch` terisolasi), `OrderQuerySupport`, `ratelimit` (`60/60` Customer, `120/60` Admin), serta masking `snap_token`/`snap_redirect_url` pada non-pending & Admin DTO.
- **Konsekuensi & Dampak:**
  - *Positif:* Menghilangkan potensi deadlock silang `CartService`/`CheckoutService` vs `buyAgain()`, menjaga latensi p95 endpoint daftar, nol duplikasi logika paginasi/LIKE escaping, dan zero leak token Snap ke konteks Admin/order selesai.
  - *Harga Teknis:* Jika terdapat $> 50$ order kedaluwarsa bersamaan di antrean Admin, sisa backlog dibatalkan pada request berikutnya atau oleh cron `php spark orders:auto-cancel` (`E2-S6`).

### [ADR-2026-12-07-B]: `MidtransGatewayInterface`, Idempotensi Snap Token, & Transisi Status Idempoten (`applyGatewayTransactionStatus`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur pembayaran Midtrans Snap Sandbox (`E2-S5`) dan Webhook Midtrans (`E2-S6`) membutuhkan integrasi server-to-server ke Midtrans Sandbox tanpa layar pilih metode ganda (`RULE-2`, `FR-16`), batas waktu bayar seragam **1 jam** (`RULE-6`, `DEC-18`), dukungan tombol *Ubah Metode* ketika percobaan bayar sebelumnya ditolak/gagal sebelum kedaluwarsa (`FR-17`), serta jaminan mutlak agar pengembalian stok tidak pernah dieksekusi ganda saat `sync` dan `webhook` atau `auto-cancel` berjalan hampir bersamaan.
- **Pilihan yang Dipertimbangkan:**
  1. Memanggil HTTP Midtrans langsung di Controller dan menerbitkan Snap Token baru pada setiap klik "Bayar Sekarang" vs abstraksi `MidtransGatewayInterface` + *idempotent token reuse* selama `orders.status = 'pending_payment'` dan `expires_at > now`.
  2. Memisahkan total logika update status antara `POST /orders/{id}/payment-status/sync` (`E2-S5a`) dan `POST /webhooks/midtrans` (`E2-S6`) vs mengekstrak satu method inti `OrderPaymentService::applyGatewayTransactionStatus(...)` dengan `SELECT ... FOR UPDATE` dan guard `stock_restored_at IS NULL`.
- **Keputusan:**
  1. Mengadopsi `MidtransGatewayInterface` (`MidtransHttpGateway` untuk produksi/sandbox nyata dan `FakeMidtransGateway` untuk PHPUnit) dengan penyimpanan `snap_token` + `snap_redirect_url` pada tabel `orders` dan *expiry* Snap dihitung dari sisa durasi `(expires_at - now)` dalam satuan menit (minimum `1` menit, maksimum `60` menit). Pemanggilan ulang `POST /orders/{id}/payment-token` selama token tersimpan masih aktif mengembalikan token yang sama secara idempoten (`reused: true`) tanpa menabrak `order_id` duplikat di Midtrans.
  2. Memusatkan transisi status pembayaran ke `OrderPaymentService::applyGatewayTransactionStatus(...)` di dalam transaksi DB atomik (`SELECT ... FROM orders WHERE id = ? FOR UPDATE`, plus penguncian `products ORDER BY id ASC FOR UPDATE` + cek `stock_restored_at IS NULL` saat `expire`/`cancel`). Status `deny` sementara menandai `payment_status = 'failed'` namun mempertahankan `status = 'pending_payment'` hingga `expires_at` lewat agar `Customer` tetap dapat memakai tombol *Ubah Metode* tanpa checkout ulang.
  3. Menambahkan *Lazy Expiry Recovery* pada `GET /orders/{id}` dan `POST /orders/{id}/payment-token`: bila order `pending_payment` telah melewati `expires_at`, sistem otomatis membatalkan order menjadi `cancelled`/`expired` dan mengembalikan stok sebelum merespons.
- **Konsekuensi & Dampak:**
  - *Positif:* Zero double-stock-restoration, 100% deterministik pada PHPUnit via `FakeMidtransGateway`, tombol *Ubah Metode* berfungsi alami selama masa 1 jam, serta `E2-S6` Webhook tinggal memverifikasi SHA-512 lalu mendelegasikan pembaruan ke `applyGatewayTransactionStatus`.
  - *Harga Teknis:* Membutuhkan kolom `snap_token`, `snap_redirect_url`, `payment_type`, `midtrans_transaction_id`, dan `stock_restored_at` yang sudah tersedia di migrasi `orders` (`E2-S4a`), serta verifikasi HTTP eksternal di luar `FOR UPDATE` lock sebelum memulai transaksi update DB.

### [ADR-2026-12-03]: Pola Pengiriman OTP `OtpMailerInterface` (SMTP + Dev Log Fallback) & *Strict Refresh Token Reuse Detection*
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur *Lupa Kata Sandi* (`FR-2`, berlaku untuk `Customer`, `Staff`, & `Owner`) membutuhkan mekanisme pengiriman OTP 6 digit yang dapat diuji deterministik di PHPUnit serta tahan terhadap pemblokiran port SMTP pada jaringan kampus saat demo UAS tanpa pernah membocorkan OTP ke respons JSON. Di sisi sesi, rotasi `refresh_tokens` membutuhkan kebijakan konsisten terhadap potensi pencurian/pemakaian ulang token lama.
- **Pilihan yang Dipertimbangkan:**
  1. *Pengiriman OTP:* `OtpMailerInterface` (driver `smtp` CI4 + driver `log` khusus `development`/`testing` *fail-closed* di `production`) vs panggilan langsung `Config\Email` SMTP tanpa fallback.
  2. *Deteksi Reuse Refresh Token:* *Strict Reuse Detection* (cabut seluruh `refresh_tokens` aktif milik `user_id` saat token `revoked` dipakai ulang) vs *Single-Token Reject* (tolak token lama saja).
- **Keputusan:**
  1. Mengadopsi abstraksi `OtpMailerInterface` dengan default `MAIL_DRIVER=smtp` di `backend/.env.example` dan `production` (*fail-closed* jika `MAIL_DRIVER=log` dicoba di `production`), serta driver `log` khusus `development`/`testing` (OTP tidak pernah masuk respons JSON API). Aktivasi SMTP Sandbox aktif (*Mailtrap*) dijadwalkan pada verifikasi integrasi `E1-S2b` dan batas akhir `E3-S5` (`/ship`).
  2. Mengadopsi *Strict Reuse Detection* pada `POST /api/v1/auth/refresh` di dalam transaksi DB atomik + `SELECT ... FOR UPDATE`.
- **Konsekuensi & Dampak:**
  - *Positif:* Pengujian *Strict TDD* PHPUnit berjalan cepat tanpa ketergantungan jaringan eksternal, demo tetap punya ban serep offline yang aman, dan akun `Owner`/`Staff`/`Customer` terlindungi dari pembajakan *refresh token* sesuai RFC 9700.
  - *Harga Teknis:* Menambah 1 interface + 2 adaptor mailer kecil di `backend/app/Services/Mail/`, serta mewajibkan implementasi *single-flight refresh lock* pada interceptor Dio di `E1-S2b` agar request paralel tidak memicu *false-positive logout*.

### [ADR-2026-12-07]: `ShippingRateGatewayInterface`, *Snapshot-Based Orders*, & Penguncian Stok Terurut (`ORDER BY id ASC FOR UPDATE`)
- **Status:** Disahkan
- **Konteks & Masalah:** Fitur Checkout 1 Layar (`E2-S4`, *Riskiest Path #1*) harus menghitung ongkir real-time RajaOngkir Komerce V2 tingkat Kecamatan, menghitung Biaya Kemasan Protektif per item tanaman hidup, mencegah *client spoofing* nominal, serta mencegah *overselling* dan *deadlock* saat dua pembeli melakukan checkout item yang sama bersamaan.
- **Pilihan yang Dipertimbangkan:**
  1. Memanggil HTTP RajaOngkir langsung di `CheckoutController` + mempercayai ongkir yang dikirim Flutter vs abstraksi `ShippingRateGatewayInterface` + re-validasi tarif ongkir di `CheckoutService`.
  2. Mengurangi stok lewat `UPDATE products SET stock = stock - ?` tanpa row-lock terurut vs `$db->transStart()` + `SELECT ... FROM products WHERE id IN (...) ORDER BY id ASC FOR UPDATE` + snapshot penuh ke `orders`/`order_items`.
- **Keputusan:**
  1. Menggunakan `ShippingRateGatewayInterface` (`RajaOngkirShippingRateGateway` untuk produksi/dev dan `FakeShippingRateGateway` untuk PHPUnit) serta mewajibkan re-validasi tarif kurir di `CheckoutService` pada mode `expedition`.
  2. Mengunci seluruh baris `products` terkait secara terurut (`ORDER BY id ASC FOR UPDATE`) dalam transaksi DB atomik, menyimpan snapshot harga/berat/kemasan/alamat pada `orders` & `order_items`, dan menyertakan kolom `stock_restored_at` sebagai *idempotency guard* untuk `E2-S6`/`E2-S8`.
- **Konsekuensi & Dampak:**
  - *Positif:* Zero *overselling*, anti-deadlock lintas transaksi konkuren, zero *client-trust* pada ongkir/harga, serta PHPUnit berjalan deterministik 0ms tanpa memakan kuota Free Tier RajaOngkir.
  - *Harga Teknis:* Mode `expedition` membutuhkan 1 panggilan gateway saat cek ongkir dan 1 panggilan verifikasi saat checkout (dapat di-cache singkat per `(origin, dest, weight, courier)` bila diperlukan).
<!-- ADR_LOG_END -->



