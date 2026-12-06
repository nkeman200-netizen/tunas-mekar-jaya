---
epic_name: "e2-s3-storefront-catalog-favorites"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 2: Dapur Operasional & Mesin Transaksi Inti"
---

# EPIK: E2-S3 — Etalase: Beranda, Eksplorasi Terpadu, Detail Produk & Favorit

> **Induk Roadmap:** [ROADMAP.md](../../ROADMAP.md) — Epik 2 (`E2-S3`, *Depends: `E2-S1`*)  
> **Cakupan PRD:** `FR-8`, `FR-9`, `FR-10`, `FR-11`, `RULE-1`, `RULE-10`, `RULE-12`, `RULE-15` ([PRD.md](../../PRD.md))

## 1. Latar Belakang & Nilai Bisnis
`E2-S3` membuka sisi etalase nyata bagi `Guest` dan `Customer` pada 4 Tab Bawah Flutter (`Beranda`, `Favorit`, `Pesanan`, `Akun`):
1. **Beranda Nyata (`FR-8`):** Kolom pencarian global, chip kategori tanaman horizontal, blok produk terpopuler/terbaru, serta blok rekomendasi produk pelengkap (pupuk/pot/sekategori).
2. **Eksplorasi & Pencarian Terpadu (`FR-9`):** 1 layar terpadu dengan riwayat pencarian terakhir (lokal), kata kunci populer, bar **Urutkan** (*Terbaru, Terlaris, Harga Terendah, Harga Tertinggi*), serta *Bottom Sheet* **Filter Lanjutan** (kategori, media tanam, rentang harga).
3. **Detail Produk (`FR-10`):** Galeri foto, harga tabular, stok tersedia, spesifikasi biologis (ukuran pot, kondisi daun, media tanam, berat gram), panduan perawatan awal, produk terkait, tombol Favorit, serta tombol `+ Keranjang` & `Beli Sekarang` (dengan auth guard `Guest` ➔ `/login`).
4. **Favorit / *Wishlist* (`FR-11`):** Tab Favorit nyata untuk `Customer` (tambah/hapus idempoten dari Detail Produk atau daftar Favorit).

Dipecah menjadi **2 fase atomik *Contract-First***:
- **Fase 1 (`E2-S3a` — Backend + Migrasi `favorites` + OpenAPI):** 7 endpoint publik & favorit + kontrak `docs/api/openapi.json`.
- **Fase 2 (`E2-S3b` — Mobile Flutter Etalase):** Beranda nyata, Eksplorasi Terpadu, Detail Produk, & Tab Favorit + *Flutter Golden Tests*.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Strict Storefront Visibility (`RULE-12`):** Endpoint publik hanya menampilkan kategori `is_active = 1` dan produk `deleted_at IS NULL AND is_active = 1` (produk arsip/nonaktif 100% tersembunyi; detailnya mengembalikan `404 NOT_FOUND`).
2. **RBAC `Guest` vs `Customer` (`RULE-10`):** Endpoint `/categories` dan `/products*` terbuka untuk `Guest`; endpoint `/favorites*` wajib `['auth', 'role:customer']` (`Guest` -> `401`, `Staff`/`Owner` -> `403`).
3. **Anti N+1 Query:** Daftar produk dan favorit memuat gambar utama secara batch via `whereIn` (`<= 3` query konstan).
4. **Idempotensi Favorit:** `POST /api/v1/favorites/{productId}` dan `DELETE /api/v1/favorites/{productId}` bersifat idempoten dengan `UNIQUE(user_id, product_id)` dan validasi eksistensi produk aktif (`404` bila produk arsip/nonaktif).

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E2-S3a`):** Backend REST API Etalase Publik, Pencarian/Filter/Urutkan, Detail Produk, & Favorit + Migrasi `favorites` + kontrak `docs/api/openapi.json` — Status: Selesai (Issue #18)
- [x] **Fase 2 (`E2-S3b`):** Mobile Flutter Beranda Nyata, Eksplorasi Terpadu, Detail Produk, & Tab Favorit — Status: Selesai (Issue #19)

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- 2026-12-07: Sesi `/feature-spec` menerbitkan GitHub Issue #18 (`E2-S3a`) dari `main` (`6bc9984`) dengan 1 migrasi baru `CreateFavoritesTable`.
- 2026-12-07 (/review PASS Issue #18 — `E2-S3a`): 0 `[CRITICAL]` & 3 `[WARNING]` diperbaiki (`Vary: Authorization`, optional `bearerAuth` OpenAPI, batas panjang `search <= 120`, & cleanup dead select). Seluruh 72 tes PHPUnit (798 assertions), `php -l` 0 error, `api_linter.py` (0 Errors, 90.5/100), dan `breaking_change_detector.py` (0 Breaking Changes) lulus 100%. Siap handoff ke Fase 2 (`E2-S3b`).
- 2026-12-07 (/review PASS Issue #19 — `E2-S3b`): Beranda nyata, Eksplorasi/Pencarian Terpadu (Riwayat/Populer/Bar Urutkan/Bottom Sheet Filter), Detail Produk (Spesifikasi Biologis, Panduan Perawatan, Produk Terkait, Toggle Favorit & Auth Guard Guest), serta Tab Favorit nyata lulus Final Quality Gate Fresh (`flutter analyze` 0 issues, `flutter test` **175/175 lulus 100%** termasuk 3 Golden Tests `402×874 px` Light Mode terinspeksi fisik, `flutter build bundle` exit 0, semua 7 berkas UI `< 247` baris & `0` hardcoded `Color(0x...)`). Epik `E2-S3` tuntas 100%.
