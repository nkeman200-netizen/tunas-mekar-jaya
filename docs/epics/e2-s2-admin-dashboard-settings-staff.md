---
epic_name: "e2-s2-admin-dashboard-settings-staff"
created_at: "2026-12-06"
status: "COMPLETED"
milestone: "Epik 2: Dapur Operasional & Mesin Transaksi Inti"
---

# EPIK: E2-S2 — Dapur Admin: Dashboard Operasional, Pengaturan Toko & Akun Karyawan (`Owner`)

> **Induk Roadmap:** [ROADMAP.md](../../ROADMAP.md) — Epik 2 (`E2-S2`, *Depends: `E1-S2`*)  
> **Cakupan PRD:** `FR-22` (Dashboard Operasional), `FR-25` (Pengaturan Toko & Akun `Staff`), `RULE-4`, `RULE-11` ([PRD.md](../../PRD.md))

## 1. Latar Belakang & Nilai Bisnis
Sub-poin `E2-S2` menghidupkan pusat kendali operasional Mode Admin (`Staff` & `Owner`):
1. **Dashboard Operasional (`Staff` & `Owner`):** Menampilkan metrik ringkas harian (pesanan hari ini, pesanan perlu diproses, pengajuan batal menunggu persetujuan — *forward-compatible* terhadap `E2-S4`, serta jumlah & daftar top 5 produk aktif dengan stok menipis `stock <= 5`).
2. **Pengaturan Toko (`Owner` Only):** Konfigurasi *origin* pengiriman RajaOngkir Komerce V2 (`origin_province_id`, `origin_city_id`, `origin_subdistrict_id`, `origin_label`), tarif **Biaya Kemasan Protektif** per item tanaman hidup (`RULE-4`), nama toko, nomor WhatsApp, dan alamat toko pada tabel singleton `store_settings`.
3. **Manajemen Akun Karyawan `Staff` (`Owner` Only):** Daftar, pencarian, tambah, ubah, dan aktif/nonaktifkan akun `Staff` dengan **pencabutan sesi instan** (*instant session revocation*: `token_version++` + revoke seluruh `refresh_tokens` dalam satu *Database Transaction*).

Sesuai pola *Contract-First* monorepo, `E2-S2` dipecah menjadi **2 fase atomik berurutan**:
1. **Fase 1 (`E2-S2a`, Backend + OpenAPI):** 7 endpoint REST API (`/api/v1/admin/dashboard`, `/api/v1/admin/store-settings`, `/api/v1/admin/staff*`) + kontrak `docs/api/openapi.json`.
2. **Fase 2 (`E2-S2b`, Mobile Flutter):** Integrasi Dashboard Operasional nyata pada `AdminShellPage` (`/admin`) serta layar khusus `Owner` untuk Pengaturan Toko (`/admin/owner/store-settings`) dan Kelola Akun Karyawan (`/admin/owner/staff`) + *Flutter Golden Tests*.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Isolasi RBAC (`RULE-11`):** `GET /admin/dashboard` dilindungi `['auth', 'role:staff,owner']`. Seluruh endpoint `/admin/store-settings` dan `/admin/staff*` wajib dilindungi `['auth', 'role:owner']`. `Guest` -> `401`, `Customer` -> `403`, `Staff` -> `403` pada rute `Owner`.
2. **Zero Migrasi Baru:** Tabel `store_settings`, `users`, `products`, dan `refresh_tokens` sudah tersedia sejak `E1-S1` (terverifikasi via `MCP MySQL`).
3. **Anti-Privilege Escalation & Target Isolation:** `POST /admin/staff` memaksa `role = 'staff'`; `PUT /admin/staff/{id}` dan `PATCH /admin/staff/{id}/status` hanya memproses user dengan `role = 'staff'` (ID milik `owner`/`customer` mengembalikan `404 NOT_FOUND`).
4. **Instant Session Revocation:** Menonaktifkan `Staff` atau mengganti password `Staff` menaikkan `token_version` dan me-revoke seluruh `refresh_tokens` aktif secara atomik dalam transaksi DB.
5. **Forward-Compatible Dashboard:** Metrik pesanan mengecek `$db->tableExists('orders')` sehingga aman sebelum `E2-S4` dan otomatis aktif begitu tabel `orders` dibuat.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E2-S2a`):** Backend REST API Dashboard Operasional, Pengaturan Toko (`Owner`), & Manajemen Akun `Staff` (`Owner`) + kontrak `docs/api/openapi.json` (Target Modul: `backend/` & `docs/api/openapi.json`) — Status: Selesai (Issue #14)
- [x] **Fase 2 (`E2-S2b`):** Mobile Flutter Dashboard Operasional Nyata, Pengaturan Toko (`Owner`), & Kelola Akun Karyawan (`Owner`) (Target Modul: `mobile/`) — Status: Selesai (Issue #15)

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- 2026-12-06: Sesi `/feature-spec` menerbitkan GitHub Issue #14 (`E2-S2a`) berbasis audit fisik `MCP MySQL` (0 migrasi baru).
- 2026-12-06 (/review PASS Issue #14 — `E2-S2a`): 0 `[CRITICAL]` & 3 `[WARNING]` diperbaiki (`like()` bebas double-escape, batas atas `origin_*_id <= 4294967295`, deklarasi header `Cache-Control: no-store`/`Retry-After` di OpenAPI). Seluruh 61 tes PHPUnit (655 assertions), `php -l` 0 error, `api_linter.py` (0 Errors, 91.1/100), dan `breaking_change_detector.py` (0 Breaking Changes) lulus 100%. Siap handoff ke Fase 2 (`E2-S2b`).
- 2026-12-06 (/review PASS Issue #15 — `E2-S2b`): 0 `[CRITICAL]` & 4 `[WARNING]` diperbaiki (`clearFeedback()` presisi, ekstraksi `AdminStaffFilterBar` agar seluruh 7 berkas UI `< 243` baris, dialog konfirmasi pencabutan sesi instan di mode Edit & Toggle, konsistensi `total` pada filter status, & re-sync normalisasi server pada form Pengaturan Toko). Seluruh Quality Gate Fresh lulus (`flutter analyze` 0 issues, `flutter test` 152/152 termasuk 3 Golden Tests `402×874 px` Light Mode terinspeksi fisik, `flutter build bundle` exit 0). Epik `E2-S2` tuntas 100%.
