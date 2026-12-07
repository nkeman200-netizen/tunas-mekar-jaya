# Changelog

Seluruh perubahan penting pada monorepo **Tunas Mekar Jaya** (`backend/` CodeIgniter 4 + `mobile/` Flutter) dicatat pada berkas ini dengan standar [Keep a Changelog](https://keepachangelog.com/id-ID/1.1.0/) dan [Semantic Versioning](https://semver.org/).

## [1.1.0] - 2026-12-07

Rilis minor yang menutup utang teknis *Push Notification FCM Native* (`ADR-2026-12-07-G` ➔ `ADR-2026-12-07-I`) serta menambahkan dokumentasi visual prototipe & panduan sistem interaktif lengkap (`61` layar Penpot).

### Added
- **Push Notification FCM Native Android 13+ (`mobile/`):**
  - Integrasi penuh `firebase_core` (`5.2.0`) dan `firebase_messaging` (`17.1.0`) bersama izin runtime Android 13+ (`POST_NOTIFICATIONS`) dan penerapan plugin Gradle `com.google.gms.google-services` (`4.4.2`) secara kondisional (aman di lingkungan CI tanpa `google-services.json`).
  - Abstraksi `PushMessagingClient`, implementasi `FirebasePushTokenProvider`, background handler `@pragma('vm:entry-point')`, dan inisialisasi fail-safe `initializeFirebaseSafely()` dengan *graceful fallback* ke `NoopPushTokenProvider` pada desktop/test.
  - Penanganan pesan *foreground* (otomatis me-refresh `UnreadNotificationsCubit` & sinyal antrean pesanan + menampilkan `SnackBar` aksi `Lihat`) serta *deep-link tap handler* (`onMessageOpenedApp` & `getInitialMessage`) berbasis whitelist RBAC (`resolvePushMessageTargetRoute`).
  - Penambahan `8` tes unit *Strict TDD* (`mobile/test/unit/firebase_push_token_provider_test.dart`; total suite Flutter kini `338/338` lulus).
- **Prototipe Visual Penpot & Panduan Sistem Interaktif (`docs/`):**
  - Pencatatan *Prototype Manifest* terverifikasi PNG (`✅ VISUAL CONTRACT: PASS`) Batch 1–6 pada 13 dokumen `docs/specs/issue-*.md` (`v2 — Customer App` `45` layar & `v2 — Mode Admin` `16` layar, `0` broken/dead-end wiring).
  - Halaman panduan teknikal interaktif mandiri `docs/guide/index.html` + `docs/guide/data.js` + `61` tangkapan layar asli Penpot (`docs/guide/screens/*.png`) berpola *Feature + State Switcher*, *4 Guided Tours Lintas-Peran*, *Galeri 61 Layar*, & *Lightbox Zoom* `<dialog>`.

### Security & Hygiene
- Menambahkan `mobile/android/app/google-services.json` ke `.gitignore` melengkapi perlindungan `backend/writable/secrets/` dan `backend/.env` (`0` berkas rahasia ter-track Git).
- Mencatat keputusan arsitektur `ADR-2026-12-07-I` pada `.agents/rules/ARCHITECTURE.md`.

## [1.0.0] - 2026-12-07

Rilis perdana aplikasi mobile commerce **Tunas Mekar Jaya** (*"Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya"*) yang menuntaskan Epik 0 hingga Epik 3 (`PRD.md` `FR-1`–`FR-28`, `RULE-1`–`RULE-15`, dan `UJ-1`–`UJ-5`).

### Added
- **Epik 0 — Fondasi Monorepo & Kontrak API:**
  - Inisialisasi struktur monorepo `backend/` (CodeIgniter 4 + MySQL/MariaDB) dan `mobile/` (Flutter + BLoC/Cubit + GoRouter + Dio), skema migrasi inti, health check `GET /api/v1/health`, token desain `DESIGN.md` (*Clean Botanical Modern* Light Mode), serta kontrak `docs/api/openapi.json` (#1 / PR #2).
- **Epik 1 — Autentikasi, Profil, Buku Alamat, Katalog Admin, & Operasional Toko:**
  - Autentikasi JWT (`HS256`, 15 menit) dengan rotasi *refresh token* sekali pakai (*single-flight refresh*), pemutusan sesi serentak via `token_version`, reset kata sandi OTP 6-digit ber-cooldown, serta RBAC 4 aktor (`Guest`, `Customer`, `Staff`, `Owner`) (#3 / PR #4, #5 / PR #6, #7).
  - Pengelolaan profil pengguna, buku alamat berjenjang tingkat Kecamatan (terintegrasi *cache* wilayah `region_cache`), dan pusat bantuan/WhatsApp toko (#8 / PR #22, #9 / PR #23).
  - Manajemen katalog & stok admin (`Staff` & `Owner`): CRUD kategori, produk dengan spesifikasi biologis (`pot_size`, `leaf_condition`, `growing_medium`, `care_tips`, `butuh_kemasan_protektif`), galeri foto utama/sekunder, pembaruan stok cepat, serta *Soft Delete* & *Restore* produk (#10 / PR #12, #11 / PR #13).
  - Dashboard ringkas operasional (`Staff` & `Owner`), pengaturan toko (alamat asal pengiriman, tarif kemasan protektif, nomor WhatsApp), dan manajemen akun `Staff` eksklusif `Owner` dengan pencabutan sesi instan (#14 / PR #16, #15 / PR #17).
- **Epik 2 — Etalase Publik, Checkout, Midtrans Snap, Pelacakan, & Pembatalan:**
  - Etalase publik ber-kurasi (*Produk Pilihan*, terlaris, terbaru), pencarian/filter/urut terpadu, detail produk spesifikasi biologis, serta *Wishlist / Favorit* `Customer` (#18 / PR #20, #19 / PR #21).
  - Keranjang belanja parsial, tombol *Beli Sekarang* tanpa mengganggu keranjang, kalkulasi ongkir real-time RajaOngkir Komerce API V2 + **Biaya Kemasan Protektif** per unit tanaman protektif, serta pemisahan tegas mode **Pengiriman Ekspedisi** vs **Ambil di Toko** (`Rp0` ongkir & kemasan) dalam satu layar checkout atomik (#24 / PR #25, #26 / PR #27).
  - Pembayaran 1 pintu **Midtrans Snap Sandbox** (WebView mobile + mekanisme *Ubah Metode* retry idempoten `-R2`), sinkronisasi status transaksi, penerima **Webhook Midtrans SHA-512** terisolasi & idempoten (termasuk deteksi *late payment* & *double payment*), serta command CLI `php spark orders:auto-cancel` untuk pembatalan otomatis pesanan belum bayar > 1 jam dan pemulihan stok (#28 / PR #29, #30 / PR #31, #32 / PR #33).
  - Pelacakan pesanan bertab (`Belum Bayar`, `Diproses`, `Dikirim`, `Selesai`, `Dibatalkan`), input resi & penyelesaian *Ambil di Toko* oleh Admin, konfirmasi `Pesanan Diterima`, fitur **Beli Lagi** aman stok & arsip, serta pengajuan pembatalan bertingkat (`pending_payment` batal instan vs `processing` `cancel_requested`) beserta persetujuan dan pencatatan **Refund** eksklusif `Owner` (#34 / PR #35, #36 / PR #37, #38 / PR #39, #41 / PR #42).
- **Epik 3 — Notifikasi, Ulasan Berfoto, Voucher, Laporan Owner, & Hardening Rilis:**
  - Registrasi device token FCM (`POST`/`DELETE /api/v1/device-tokens`), pengiriman notifikasi status pesanan/refund, serta layar **Kotak Masuk Notifikasi** lengkap dengan *unread badge* (#43 / PR #44, #45 / PR #46).
  - Ulasan & rating produk terverifikasi (*completed order item*, hingga 3 foto multipart), penyamaran nama pembeli di etalase publik (`Masking` bebas PII), dan **Moderasi Ulasan** eksklusif `Owner` (#47 / PR #48, #49 / PR #50).
  - Voucher diskon non-stackable (`fixed` & `percentage` dengan batas diskon maks, min belanja, kuota, dan periode aktif), validasi harga real-time di layar checkout, pemulihan kuota otomatis saat pembatalan, serta rekomendasi produk sejenis tersedia (#51 / PR #52, #53 / PR #54).
  - **Laporan Ringkas Penjualan** eksklusif `Owner` (`Hari Ini`, `7 Hari`, `30 Hari`, `Bulan Ini`, `Rentang Tanggal` 90 hari dalam zona waktu `Asia/Jakarta` WIB) menampilkan omzet kotor, potongan refund/batal, omzet bersih, rincian harian, dan produk terlaris (#55 / PR #56, #57 / PR #58).
  - Pengujian integrasi *end-to-end* `EndToEndJourneysApiTest` (`UJ-1`–`UJ-5` lintas aktor) dan dokumentasi rilis & demo (`DEMO_UAS_CHEAT_SHEET.md`) (#59).

### Security & Hardening
- Verifikasi *Secret Hygiene*: nol berkas `.env*`, kunci privat, atau konfigurasi rahasia ter-track Git; dilindungi `.gitignore` dan dilengkapi `backend/.env.example`.
- Perlindungan *Production Fail-Closed*: `backend/app/Config/Services.php` menolak `MAIL_DRIVER=log` atau `FCM_DRIVER=null` saat `CI_ENVIRONMENT=production`; `mobile/lib/core/config/app_config.dart` menolak `API_BASE_URL` non-HTTPS saat `kReleaseMode`.
- Integritas transaksi dan anti-IDOR: seluruh mutasi stok, kuota voucher, dan pembatalan berjalan dalam transaksi database atomik (`SELECT ... FOR UPDATE`), sementara seluruh endpoint milik `Customer` mengembalikan `404 Not Found` seragam terhadap akses lintas akun.

### Known Limitations / Technical Debt
- **Push Notification Android (`ADR-2026-12-07-G`):** Klien Flutter saat ini menggunakan `NoopPushTokenProvider` + sinkronisasi **Kotak Masuk Notifikasi** secara *in-app polling* hingga proyek Firebase (`google-services.json`) dan paket `firebase_core` / `firebase_messaging` ditambahkan untuk distribusi rilis produksi.
- **Android Release Keystore:** Berkas `mobile/android/app/build.gradle.kts` saat ini masih menunjuk `signingConfigs.getByName("debug")` untuk `buildTypes.release`; wajib diganti dengan *keystore* produksi sebelum unggah ke Google Play Store.
