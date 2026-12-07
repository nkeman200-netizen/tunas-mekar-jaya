---
epic_name: "E3-S2: Sistem Ulasan, Rating Bintang, Foto Testimoni & Moderasi (Owner)"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 3: Pengayaan Etalase, Eksplorasi Fitur & Rilis"
---

# EPIK E3-S2: Sistem Ulasan, Rating Bintang, Foto Testimoni & Moderasi (`Owner`)

## 1. Latar Belakang & Nilai Bisnis
Pembeli tanaman hias (`Guest` & `Customer`) membutuhkan bukti kondisi fisik tanaman nyata (rating bintang + foto testimoni dari pembeli terverifikasi) sebelum memutuskan pembelian (`FR-10`, `FR-27`). Di sisi lain, kios membutuhkan perlindungan agar ulasan hanya berasal dari pesanan berstatus `Selesai` dengan batas maksimal **3 foto per item (maks. 2 MB/foto)** (`RULE-13`, `DEC-21`), pemantauan ulasan oleh `Staff` & `Owner` (`FR-23`), serta tombol **Sembunyikan (Moderasi)** eksklusif `Owner` untuk menyaring ulasan spam tanpa menghapus data historis (`RULE-11`).

## 2. Konsensus Arsitektur & Invariant Inti
1. **Verified Buyer & Completed-Only (`RULE-13`):** Ulasan hanya dapat dikirim oleh pemilik sah pesanan dengan `orders.status = 'completed'`, dengan constraint `UNIQUE (order_item_id)` agar tiap item per transaksi hanya dapat diulas satu kali.
2. **Reuse Storage Validasi Gambar & Zero Orphan File (`DEC-21`):** Mengunggah maks. 3 foto (`images[]`) bersama ulasan dalam satu endpoint `multipart/form-data` (mendukung juga JSON murni tanpa foto), memanfaatkan `LocalProductImageStorage` (`/uploads/reviews`, batas 2 MB/file, MIME `finfo` + `getimagesize()` JPG/PNG/WebP), dan otomatis membersihkan file jika transaksi DB gagal.
3. **Agregasi Rating Atomik (`System`):** Kolom cache `products.rating_avg` (`DECIMAL(3,2)`) & `products.review_count` (`INT UNSIGNED`) dihitung ulang secara atomik di bawah `SELECT id FROM products WHERE id = ? FOR UPDATE` hanya dari ulasan `is_hidden = 0` setiap kali ulasan dibuat atau dimoderasi.
4. **Isolasi Moderasi `Owner` (`RULE-11`):** `Staff` & `Owner` dapat membaca seluruh daftar ulasan admin (`GET /api/v1/admin/reviews`), namun aksi sembunyikan/tampilkan (`PATCH /api/v1/admin/owner/reviews/{id}/visibility`) bersifat eksklusif `Owner` (`403` untuk `Staff`).
5. **Kompresi Klien Flutter:** Mobile Flutter wajib mengompres foto di sisi perangkat sebelum upload agar berada di bawah batas 2 MB/foto dan ramah kuota pengguna.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E3-S2a`):** Backend REST API Ulasan, Foto Testimoni, Agregasi Rating, & Moderasi `Owner` (`backend/`) — **Status: Selesai (Issue #47)**
- [x] **Fase 2 (`E3-S2b`):** Mobile Flutter Form *Tulis Ulasan* + Kompresi Foto, Integrasi Ulasan di Detail Produk/Katalog/Pesanan, & Layar Admin `/admin/reviews` (`mobile/`) — **Status: Selesai (Issue #49)**

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- **[2026-12-07] Inisiasi Epik (`E3-S2`):** Memecah epik menjadi Fase 1 Backend (`E3-S2a`, Issue #47) dan Fase 2 Mobile Flutter (`E3-S2b`). Reuse `LocalProductImageStorage` untuk menghindari duplikasi logika validasi MIME/dimensi.
- **[2026-12-07] Selesai Fase 1 (`E3-S2a` / Issue #47):** Migrasi `2026-12-07-000014_CreateReviewsAndRatingColumns.php` (`reviews`, `review_images`, kolom cache `products.rating_avg` & `review_count`), `ReviewService` (pre-check nol disk I/O untuk request invalid, locking `orders -> order_items -> products FOR UPDATE` sebelum consistent read view `reviews` anti-MVCC lost update & anti-gap-lock deadlock `[ADR-2026-12-07-H]`, zero orphan cleanup, masking PII reviewer publik `ReviewDto::maskReviewerName()`), 4 endpoint REST API (`/products/{idOrSlug}/reviews`, `/orders/{orderId}/items/{orderItemId}/review`, `/admin/reviews`, `/admin/owner/reviews/{id}/visibility`), enrichment seluruh loader `OrderDto` & `StorefrontCatalogService`, serta `docs/api/openapi.json` (`0 Errors`, `0 Breaking Changes`). Lulus `149/149` PHPUnit (`1776` assertions) dan Adversarial Code Review `CLEAN`. Siap masuk Fase 2 (`E3-S2b`).
- **[2026-12-07] Selesai Fase 2 (`E3-S2b` / Issue #49):** Implementasi fitur `mobile/lib/features/reviews/` (`ProductReviewsPage`, `WriteReviewPage`, `AdminReviewsPage`, `ProductReviewsCubit`, `WriteReviewCubit`, `AdminReviewsCubit`), integrasi `StorefrontProductCard` (rating di baris footer tanpa overflow `childAspectRatio: 0.76`), `StorefrontProductDetailContent` (rating & sebaran bintang + 3 ulasan terbaru), `CustomerOrderDetailPage` ("Tulis Ulasan" vs "Sudah Diulas"), `AppConfig.resolveMediaUrl`, `AuthInterceptor` snapshot `FormData.clone()` saat `onRequest` untuk retry `401 TOKEN_EXPIRED`, `redirect_sanitizer.dart` + GoRouter RBAC (`Staff` pantau vs `Owner` moderasi). Lulus `flutter analyze` (0 issues), `308/308` `flutter test` (termasuk Golden PNG `402×874`), APK debug build, dan Adversarial Code Review `CLEAN`. Epik `E3-S2` selesai penuh (`COMPLETED`).
