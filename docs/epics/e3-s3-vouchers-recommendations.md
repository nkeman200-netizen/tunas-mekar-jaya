---
epic_name: "E3-S3: Voucher Diskon Non-Stackable & Rekomendasi Produk Pelengkap"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 3: Pengayaan Etalase, Eksplorasi Fitur & Rilis"
---

# EPIK E3-S3: Voucher Diskon *Non-Stackable* & Rekomendasi Produk Pelengkap

## 1. Latar Belakang & Nilai Bisnis
Untuk meningkatkan konversi belanja dan nilai transaksi rata-rata (*Average Order Value*), `Owner` perlu mengelola kode promo/voucher diskon terstruktur (`FR-28`), sementara pembeli menerima rekomendasi produk pelengkap (pupuk, media tanam, pot, dan produk terkait lainnya) di Beranda dan Detail Produk (`FR-10`, `FR-28`). Seluruh diskon wajib bersifat ***non-stackable*** (**maksimal 1 kode voucher per Checkout**) dengan perhitungan potongan dan kuota dieksekusi penuh di Backend agar `gross_amount` Midtrans Snap selalu identik dengan tagihan aplikasi (`RULE-14`, `DEC-20`).

## 2. Konsensus Arsitektur & Invariant Inti
1. **Non-Stackable Single Voucher (`RULE-14`, `DEC-20`):** Maksimal 1 `voucher_code` per transaksi Checkout; ditolak bila dikirim bertumpuk.
2. **Validasi & Perhitungan Diskon di Server:** Basis `min_purchase` dan kalkulasi diskon (`fixed` atau `percentage` dibulatkan `floor` serta dibatasi `max_discount_amount`) dihitung dari `subtotal` produk (tidak memotong ongkir maupun kemasan protektif), dengan batas pengaman agar `total_amount >= 1` sehingga `gross_amount` Midtrans Snap selalu valid.
3. **Penguncian Kuota Atomik & Pemulihan Idempoten:** `CheckoutService` mengunci `products` (`ORDER BY id ASC FOR UPDATE`) lalu mengunci `vouchers` (`FOR UPDATE`) dan menaikkan `used_count + 1` dengan guard `used_count < quota`. Saat pesanan `cancelled`/`expired` dan stok dipulihkan (`restoreLockedOrderStock()` dengan `stock_restored_at IS NULL`), `used_count` voucher ikut dikembalikan tepat satu kali.
4. **Isolasi CRUD `Owner` (`RULE-11`):** Manajemen voucher (`GET/POST/PUT /api/v1/admin/owner/vouchers...`, `PATCH .../toggle`) eksklusif `Owner`; `Staff` & `Customer` mendapat `403`.
5. **Rekomendasi Produk Pelengkap Non-ML (`FR-10`, `FR-28`):** Prioritas produk tersedia (`stock > 0`) dan pelengkap berkebun (`butuh_kemasan_protektif = 0`) di Beranda (`complementary_products`) serta relasi pelengkap/sekategori di Detail Produk (`related_products`).

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E3-S3a`):** Backend REST API Voucher Diskon *Non-Stackable*, Kunci & Pemulihan Kuota Atomik, Penguatan Rekomendasi Pelengkap, & OpenAPI (`backend/`) — **Status: Selesai (Issue #51)**
- [x] **Fase 2 (`E3-S3b`):** Mobile Flutter Layar Kelola Voucher Eksklusif `Owner` (`/admin/owner/vouchers`), Penerapan 1 Kode Voucher pada Checkout 1 Layar sinkron Midtrans, & Verifikasi Blok Rekomendasi Pelengkap (`mobile/`) — **Status: Selesai (Issue #53)**

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- **[2026-12-07] Inisiasi Epik (`E3-S3`):** Memecah epik menjadi Fase 1 Backend (`E3-S3a`, Issue #51) dan Fase 2 Mobile Flutter (`E3-S3b`). Tabel `orders` sudah memiliki `voucher_code` & `discount_amount`, serta `OrderPaymentService` sudah mendukung baris item negatif `DISCOUNT` di Midtrans Snap.
- **[2026-12-07] Selesai Fase 1 (`E3-S3a` / Issue #51):** Migrasi `2026-12-08-000015_CreateVouchersTable.php` (`vouchers` + `orders.voucher_id` FK), `VoucherService` (validasi ketat ISO-8601 UTC + cek kalender `getLastErrors`, mutabilitas kode `VOUCHER_CODE_IMMUTABLE` saat ada histori `orders`, `intdiv` diskon tanpa IEEE-754 float, proteksi `gross_amount >= 1` Midtrans, `escapeLikeString` ber-`ESCAPE` non-double-escape, & penguncian `cart_items -> products -> vouchers FOR UPDATE`), `AdminOwnerVoucherController` (`GET/POST/PUT /admin/owner/vouchers`, `PATCH .../toggle`), `CheckoutVoucherController` (`POST /checkout/validate-voucher` tanpa bocorkan field internal Owner), pengembalian kuota idempoten di `OrderPaymentService::restoreLockedOrderStock()`, penguatan urutan stok `complementary_products`/`related_products` di `StorefrontCatalogService`, & `docs/api/openapi.json` (`0 Errors`, `0 Breaking Changes`). Lulus `155/155` PHPUnit (`1843` assertions) & Adversarial Code Review `CLEAN`. Siap masuk Fase 2 (`E3-S3b`).
- **[2026-12-07] Selesai Fase 2 (`E3-S3b` / Issue #53):** Implementasi penuh fitur `mobile/lib/features/vouchers/` (`AdminOwnerVouchersPage`, `VoucherFormDialog` dengan penguncian kode saat `usedCount > 0` & penahanan error server 409/422 di dialog, `OwnerVouchersCubit`), integrasi 1 kode voucher non-stackable di `CheckoutPage` / `CheckoutCubit` (`_voucherRequestSeq` + snapshot ongkir/kemasan + `canSubmit` guard + penahan tombol `Buat Pesanan` bila kode belum diterapkan + baris diskon di `CheckoutSummaryCard`), wiring `AppAuthDependencies` / `main.dart` / `app.dart` / `app_router.dart`, serta test unit/bloc/widget/golden (`402×874 px` Light Mode). Lulus `flutter analyze` (`0 issues`), `323/323` `flutter test`, `flutter build apk --debug`, & Adversarial Code Review `CLEAN`. Epik `E3-S3` selesai penuh (`COMPLETED`).
