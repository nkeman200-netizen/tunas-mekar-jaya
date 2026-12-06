---
epic_name: "e1-s3-profile-address-help"
created_at: "2026-12-06"
status: "COMPLETED"
milestone: "Epik 1: Fondasi Aplikasi & MVP Inti"
---

# EPIK: E1-S3 — Manajemen Profil, Buku Alamat Multi-Lokasi, & Bantuan Toko

> **Induk Roadmap:** [ROADMAP.md](../../ROADMAP.md) — Epik 1 (`E1-S3`, *Depends: `E1-S2`*)  
> **Cakupan PRD:** `FR-5`, `FR-6`, `FR-7`, `RULE-9`, `DEC-16` ([PRD.md](../../PRD.md))

## 1. Latar Belakang & Nilai Bisnis
Sub-poin `E1-S3` melengkapi pengalaman dasar akun pengguna (`Customer` dan `Guest`) pada **Tunas Mekar Jaya**: pengelolaan biodata profil, Buku Alamat multi-lokasi berwilayah resmi (Provinsi → Kota → Kecamatan + *handling notes*) sebagai prasyarat mutlak `E2-S4` Checkout, serta Halaman Bantuan (daftar FAQ & tautan langsung WhatsApp Toko untuk pertanyaan atau keluhan pasca-terima sesuai `RULE-9`).

Karena cakupan `E1-S3` melintasi dua layer besar monorepo (`backend/` CI4 + MySQL + RajaOngkir Komerce V2 + OpenAPI dan `mobile/` Flutter multi-layar + package `url_launcher`), pengerjaan dipecah menjadi **2 fase atomik berurutan** (*Contract-First*) agar PR tetap ramping, tes *Strict TDD* terisolasi, dan kontrak `docs/api/openapi.json` terkunci lebih dulu sebelum implementasi mobile.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Profil Aman (`FR-5`):** Pada Edit Profil, `email` dan `role` bersifat *read-only* (kekal); hanya `name` dan `phone` yang dapat diperbarui melalui `PUT /api/v1/profile`.
2. **Cache-Aside Wilayah RajaOngkir Komerce V2 + Stale-If-Error:** Daftar wilayah (`Provinsi → Kota → Kecamatan`) diambil melalui `RegionGatewayInterface` dan disimpan di tabel `region_cache` MySQL CI4 (TTL panjang 30 hari) untuk melindungi kuota ~100 hit/hari sekaligus tetap menyala saat offline/error jika cache lama tersedia.
3. **Snapshot Denormalisasi Terverifikasi pada `user_addresses`:** Tabel alamat menyimpan `province_id`, `province_name`, `city_id`, `city_name`, `subdistrict_id`, `subdistrict_name` yang diverifikasi server dari `region_cache` saat `POST`/`PUT` sehingga `region_cache` tetap bebas di-refresh/TTL tanpa memutus alamat pelanggan.
4. **Atomic Single-Primary, Hard Limit 10 Alamat, & Anti-IDOR:** Diterapkan *hard limit* maksimal **10 alamat tersimpan per akun** (*Flat List* tanpa paginasi, tetap dilindungi `RateLimitFilter`), setiap endpoint `/addresses*` diproteksi `role:customer` + isolasi `user_id` (`404 NOT_FOUND` anti-enumeration untuk akses silang), setiap mutasi `is_default` atau hapus alamat utama memakai DB transaction + `SELECT id FROM users WHERE id = ? FOR UPDATE`, serta penolakan eksplisit `422` jika alamat utama dikirim `is_default: false` langsung via `PUT`.
5. **Bantuan Terkurasi (`FR-7`, `RULE-9`):** Konten FAQ pada v1 bersifat statis di aplikasi Flutter dan diakses lewat Tab Akun (untuk `Guest` & `Customer`), sementara `whatsapp_number` toko ditarik dinamis melalui endpoint publik `GET /api/v1/store/help`.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E1-S3a`):** Backend REST API Profil, *Cache* Wilayah RajaOngkir V2 (`region_cache`), Buku Alamat (`user_addresses`), Info Bantuan Publik (`/store/help`), & Kontrak `docs/api/openapi.json` (Target Modul: `backend/` & `docs/api/openapi.json`) — Status: Selesai (Issue #8)
- [x] **Fase 2 (`E1-S3b`):** Mobile Flutter UI & BLoC/Cubit untuk Edit Profil, Buku Alamat + Cascading Picker Wilayah + *Handling Notes*, serta Halaman Bantuan FAQ Statis + WhatsApp (`url_launcher`) (Target Modul: `mobile/`) — Status: Selesai (Issue #9)

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- 2026-12-06: Sesi `/feature-spec` untuk `E1-S3` menyepakati pemecahan menjadi `E1-S3a` (Backend + OpenAPI, Issue #8) dan `E1-S3b` (Mobile Flutter, Backlog). Handoff ke Fase 2 (`E1-S3b`): pastikan `url_launcher` ditambahkan ke `mobile/pubspec.yaml`, sediakan *graceful fallback* salin nomor jika perangkat tidak memiliki WhatsApp, siapkan pintu masuk Pusat Bantuan di Tab Akun untuk mode `Guest` maupun `Customer`, serta kunci toggle `is_default` saat mengedit alamat yang sudah utama (`PUT` menolak `422` bila dimatikan langsung) dan tangani pesan batas maksimal 10 alamat.
- 2026-12-06 (Design Review & Plan Audit #8): Disahkan *hard limit* 10 alamat/akun dengan *Flat List* `GET /api/v1/addresses`, *Hard Delete* `user_addresses` (mewajibkan snapshot alamat pada `orders` di `E2-S4`), serta akses `/api/v1/profile` untuk seluruh role terautentikasi (`Customer`, `Staff`, `Owner`).
- 2026-12-06 (Adversarial Plan Review #8): Dipisahkan pemanggilan `RegionService::verifyHierarchy()` keluar dari lock transaksi `FOR UPDATE`; dikunci kontrak serializer DTO ketat (`numberNative = false` pada MySQLi); ditambahkan parameter query opsional `province_id` pada `GET /api/v1/regions/subdistricts` untuk *cold-cache self-healing* saat layar Edit Alamat `E1-S3b` dibuka.
- 2026-12-06 (/review PASS Issue #8 — `E1-S3a`): Seluruh 82 tes PHPUnit (854 assertions) dan `php -l` 0 error lulus 100% setelah perbaikan *Adversarial Code Review* (`JsonRequestValidationTrait` strict key whitelist, `RajaOngkirRegionGatewayTest`, `RegionService` stale-log + in-memory sort, batas `INT UNSIGNED`, dan sinkronisasi header OpenAPI). Handoff ke Fase 2 (`E1-S3b`): gunakan parameter opsional `province_id` saat memuat kecamatan pada layar Edit Alamat.
- 2026-12-06 (Adversarial Plan Review #9 — `E1-S3b`): Ditutup celah guard rute dinamis `:id` di `AppRouter` + diperluas whitelist `sanitizeCustomerRedirect()` (Opsi A), ditambah monotonic sequence counter pada `AddressFormCubit` anti *stale overwrite* + fallback `GET /api/v1/addresses/{id}`, didaftarkan `/store/help` ke `AuthInterceptor._publicPaths`, serta dipilih `ServerFailure(statusCode: 404)` (Opsi B) untuk menjaga stabilitas `AuthSessionCubit`.
- 2026-12-06 (/review PASS Issue #9 — `E1-S3b`): Lulus Quality Gate Tier 1–4 (`flutter analyze` 0 issues, `flutter test` 176/176 passed termasuk 5 Golden PNG `402×874` Light Mode, dan `flutter build bundle` exit code 0) setelah perbaikan *Adversarial Code Review* 3-Lensa (`main.dart`/`app.dart` wiring `AuthInterceptor` & cleanup `DioClient`, guard `selectProvince`/`selectCity` Mode Edit + `isClosed`, pemecahan `AddressFormPage` `< 250` baris ke `AddressFormFields`, tombol `Coba Lagi` initial load error, empty state CTA `AddressListPage`, serta test regresi penuh). Epik `E1-S3` dinyatakan tuntas 100% secara lokal (`status: "COMPLETED"`).
