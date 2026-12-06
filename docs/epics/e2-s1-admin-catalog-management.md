---
epic_name: "e2-s1-admin-catalog-management"
created_at: "2026-12-06"
status: "COMPLETED"
milestone: "Epik 2: Dapur Operasional & Mesin Transaksi Inti"
---

# EPIK: E2-S1 — Dapur Admin: Manajemen Katalog, Stok & Kategori (`Staff` & `Owner`)

> **Induk Roadmap:** [ROADMAP.md](../../ROADMAP.md) — Epik 2 (`E2-S1`, *Depends: `E1-S2`*)  
> **Cakupan PRD:** `FR-22`, `RULE-11`, `RULE-12`, `RULE-15` ([PRD.md](../../PRD.md))

## 1. Latar Belakang & Nilai Bisnis
Sub-poin `E2-S1` membangun tulang punggung operasional katalog di Mode Admin (`Staff` & `Owner`) sehingga karyawan toko dapat mengelola kategori, menambah/memperbarui produk beserta spesifikasi biologis tanaman (`pot_size`, `leaf_condition`, `growing_medium`, `care_tips`) dan penanda `butuh_kemasan_protektif`, mengunggah foto produk langsung dari kamera/galeri, mengatur stok secara cepat, serta mengarsipkan produk tanpa merusak riwayat transaksi (*Soft Delete*).

Sesuai pola *Contract-First* monorepo, `E2-S1` dipecah menjadi **2 fase atomik berurutan**:
1. **Fase 1 (`E2-S1a`, Backend + OpenAPI):** Mengunci seluruh 14 endpoint `/api/v1/admin/categories*` dan `/api/v1/admin/products*` pada CodeIgniter 4 beserta kontrak `docs/api/openapi.json`.
2. **Fase 2 (`E2-S1b`, Mobile Flutter):** Membangun layar Mode Admin Flutter (`/admin/catalog`) yang mengonsumsi kontrak `E2-S1a`, termasuk unggah foto kamera/galeri (`image_picker`) dan verifikasi visual *Flutter Golden Tests*.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Isolasi RBAC (`RULE-11`):** Seluruh endpoint `/api/v1/admin/categories*` dan `/api/v1/admin/products*` wajib dilindungi `['auth', 'role:staff,owner']` (+ `ratelimit` pada endpoint mutasi/upload). `Guest` ditolak `401`, `Customer` ditolak `403`.
2. **Strict Soft Delete (`RULE-12`):** `DELETE /api/v1/admin/products/{id}` wajib menjalankan *Soft Delete* (`deleted_at = NOW()`, `is_active = 0`), bukan hapus fisik. Tersedia `POST /api/v1/admin/products/{id}/restore` untuk memulihkan arsip (`deleted_at = NULL`, `is_active = 1`).
3. **Anti-Orphan Category:** `DELETE /api/v1/admin/categories/{id}` hanya diizinkan jika **0 produk** (termasuk arsip `deleted_at IS NOT NULL`) merujuk kategori tersebut; jika masih digunakan, kembalikan `409 CONFLICT` (`CATEGORY_IN_USE`) agar konsisten dengan FK `ON DELETE RESTRICT`.
4. **Media Upload Aman & Atomic Single-Primary:** Upload foto produk (`multipart/form-data`, field `image`) memvalidasi MIME riil (`finfo`: `image/jpeg`, `image/png`, `image/webp`), ukuran maksimal 2 MB, maksimal 5 foto per produk, nama file acak kriptografis di `public/uploads/products/` via `ProductImageStorageInterface`, dan penguncian baris `SELECT id FROM products WHERE id = ? FOR UPDATE` untuk menjamin kuota 5 foto & tepat 1 `is_primary = 1`.
5. **Anti N+1 Query & Paginasi:** `GET /api/v1/admin/products` mendukung `page`, `per_page` (default 20, max 50), `search`, `category_id`, `status` (`active|inactive|archived|all`), dan `low_stock` (`true` => `stock <= 5`), memuat kategori & foto secara batch (`whereIn`) dalam `<= 3` query SQL.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E2-S1a`):** Backend REST API Admin Kategori, Produk, Stok, Upload/Hapus Foto Produk, Arsip *Soft Delete* & *Restore*, RBAC `role:staff,owner`, & kontrak `docs/api/openapi.json` (Target Modul: `backend/` & `docs/api/openapi.json`) — Status: Selesai (Issue #10)
- [x] **Fase 2 (`E2-S1b`):** Mobile Flutter Mode Admin Katalog, Stok, Kategori, Upload Foto Kamera/Galeri, & Arsip/*Restore* (Target Modul: `mobile/`) — Status: Selesai (Issue #11)

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- 2026-12-06: Sesi `/feature-spec` menerbitkan GitHub Issue #10 (`E2-S1a`) dan mengunci arsitektur *Contract-First* 2 fase tanpa migrasi database baru (tabel `categories`, `products`, `product_images` dari `E1-S1` sudah lengkap).
- 2026-12-06 (Adversarial Plan Review #10 — `E2-S1a`): Dikunci Query Builder eksplisit untuk `softDelete()`/`restore()` (anti trap `$allowedFields` CI4), retry loop `1062` + fallback slug + immutable slug saat `PUT`, validasi `getimagesize()` + `realpath()` + `.htaccess` upload, `FOR UPDATE` + catch `1451` pada hapus kategori, `LEFT JOIN categories` (3 query konstan) + `escapeLikeString` pada pencarian produk, serta penyeragaman `BAD_REQUEST` + penambahan enum error baru di `docs/api/openapi.json`.
- 2026-12-06 (/review PASS Issue #10 — `E2-S1a`): Seluruh 65 tes PHPUnit (690 assertions), `php -l` 0 error, `api_linter.py` (0 Errors, 93.5/100), dan `breaking_change_detector.py` (0 Breaking Changes) lulus 100% pasca perbaikan Adversarial Code Review 3-Lensa (single rollback point, cek `transStatus()`, batas overflow `page <= 100000`, `bearerAuth` & `allOf` OpenAPI, disk I/O di luar `FOR UPDATE`, serta catch FK `1452`). Siap handoff ke Fase 2 (`E2-S1b`).
- 2026-12-06 (/review PASS Issue #11 — `E2-S1b`): Seluruh layar Mode Admin Flutter (`AdminCatalogPage`, `AdminCategoryListPage`, `AdminProductFormPage`, upload kamera/galeri via `image_picker`, Quick Stock, & Soft-Delete/Restore) lulus Final Quality Gate Fresh (`flutter analyze` 0 issues, `flutter test` 153/153 lulus termasuk 3 Golden Tests `402×874 px` Light Mode, `flutter build bundle` exit 0) pasca perbaikan 2 `[CRITICAL]` & 8 `[WARNING]` dari Adversarial Code Review 3-Lensa (anti stale `mutationNotice`, guard `validCategoryId`, ekstraksi widget `< 230` baris, konsistensi filter `lowStockOnly`, validasi client ekstensi & ukuran <= 2 MB, paralel fetch `initializeEdit`, `hasImageMutation` pop refresh, & empty state filter vs murni). Epik `E2-S1` tuntas 100%.
