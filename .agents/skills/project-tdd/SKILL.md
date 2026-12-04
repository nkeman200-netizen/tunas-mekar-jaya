---
name: project-tdd
description: >-
  SOP Test-Driven Development (/tdd). Fase spesifikasi pengujian berlapis sebelum kode produksi.
forge_version: "3.2.0"
forged_at: "2026-12-01"
updated_at: "2026-12-03"
project_name: "Tunas Mekar Jaya"
---
# SOP TEST-DRIVEN DEVELOPMENT (`/tdd`)
# DOMAIN: Tunas Mekar Jaya

## 📦 OUTPUT ARTIFACTS MAPPING
| Aksi / Permintaan | Artefak Hasil Kerja | Lokasi Penyimpanan Fisik |
| :--- | :--- | :--- |
| Perumusan Tes (`/tdd`) | Berkas Pengujian Otomatis (Red Phase) | Direktori tes proyek (e.g. `tests/`, `src/__tests__/`) |

---

## 🧪 PROTOKOL TEST-DRIVEN DEVELOPMENT (`/tdd`)
Saat pengguna menjalankan perintah `/tdd`:

Ini adalah **"Fase Spesifikasi"**, BUKAN fase implementasi. AI dan developer HANYA fokus menyusun skenario pengujian berdasarkan *Plan* hingga tes tersebut dipastikan gagal (*Red*).

### 1. 🛑 LARANGAN MUTLAK KODE PRODUKSI (STRICT RED PHASE)
- Di dalam sesi `/tdd`, AI **DILARANG KERAS** menyajikan atau menulis kode produksi:
- **Backend (`backend/app/` — CodeIgniter 4):** `Config/Routes.php`, `Filters/` (`AuthFilter`, `RoleFilter`, `RateLimitFilter`), `Controllers/Api/V1/`, `Services/` (`StockReservationService`, `CheckoutService`, `MidtransService`, `RajaOngkirService`, `FcmService`, `VoucherService`, `RefundService`), `Repositories/`, `Models/`, dan `Database/Migrations/` (produksi).
- **Mobile (`mobile/lib/` — Flutter):** `core/theme/`, `core/network/` (`Dio` interceptor), `core/router/` (`GoRouter` guards), `features/*/data/` (models, datasources, repositories impl), `features/*/domain/` (entities, contracts), serta `features/*/presentation/` (`bloc`/`cubit`, pages, & widgets).
- Jika pengguna meminta kode produksi untuk memperbaiki tes yang gagal, AI **WAJIB MENOLAK** dan mengarahkan mereka secara tegas: *"Tes kita sudah berhasil gagal (Red) sesuai ekspektasi. Silakan panggil perintah `/execute` untuk mulai menulis kode produksi agar tes ini menjadi hijau (Green)."*

### 2. 🎯 RUANG LINGKUP WAJIB (MANDATORY TEST SCOPE)
AI **WAJIB** membuat jenis tes yang relevan untuk setiap fitur/tiket:
1. **Backend Unit Test (`backend/tests/unit/` — PHPUnit):** Isolasi *Service Layer* — kalkulasi ongkir + **Biaya Kemasan Protektif** khusus item `butuh_kemasan_protektif = true` (Ekspedisi vs Rp0 Ambil di Toko & produk non-tanaman), maksimal **1 Voucher *non-stackable***, verifikasi **`SHA-512 signature_key`** Midtrans & *idempotency*, transisi status & pembatalan bertingkat (`RULE-7`), serta validasi 3 foto @2 MB (`RULE-13`).
2. **Backend Feature / HTTP & DB Integration Test (`backend/tests/feature/` — PHPUnit + `FeatureTestTrait` & `DatabaseTestTrait`):** Seluruh endpoint `/api/v1/*` sinkron `docs/api/openapi.json` — *happy path*, validasi (`422`), JWT & rotasi `refresh_tokens` (`401`), isolasi RBAC 5 aktor & anti-IDOR (`403`), *DB Transaction* & kunci stok Checkout, *Auto-Cancel* **1 jam**, *Soft Delete* (`deleted_at`), serta *caching* wilayah RajaOngkir di MySQL.
3. **Mobile Unit Test (`mobile/test/unit/` — `flutter test` + `mocktail`):** *JSON parsing* DTO terhadap `docs/api/openapi.json`, pemformatan harga/timer, validator form, & pemetaan *Repository* termasuk error `Dio`.
4. **Mobile BLoC / Cubit State Test (`mobile/test/bloc/` — `bloc_test` + `mocktail`):** Seluruh transisi state (`Initial`, `Loading`, `Loaded`, `Empty`, `Error`) — *Checkbox* parsial Keranjang, toggle Ekspedisi ↔ Ambil di Toko, filter/sortir, guard `Guest`, tab *Pesanan Saya*, & Mode Admin `Staff` vs `Owner`.
5. **Mobile Widget Test (`mobile/test/widget/` — `flutter test`):** Render UI kritis, 5 state wajib (*Default, Loading/Skeleton, Empty, Error+Retry/Ubah Metode, Disabled*), ketiadaan elemen terlarang (`COD`, pilih metode ganda sebelum Snap, *badge* AI-Slop), & *double-submit lock* tombol Checkout.

### 3. 🏭 MANDAT DATA DUMMY (DATA FIXTURE YANG SEHAT)
- AI **DILARANG** menggunakan data statis/manual untuk *setup* data tes.
- AI **WAJIB** menggunakan mekanisme *data fixture* standar tech stack ini:
- **Backend CodeIgniter 4 (PHPUnit):** Database uji terisolasi (`tunas_mekar_jaya_test` via `phpunit.xml` / `.env.testing`), **`DatabaseTestTrait`** (`$refresh = true`), **`CodeIgniter\Test\Fabricator`**, serta *Test Seeders* deterministik (akun fixture `Owner`, `Staff`, `Customer`, produk `butuh_kemasan_protektif = true` vs `false`, cache wilayah RajaOngkir fixture). Seluruh panggilan pihak ketiga (**Midtrans Sandbox**, **RajaOngkir Komerce V2**, **FCM**) **WAJIB di-*mock/stub*** agar cepat, deterministik, *offline-safe*, dan anti boros kuota 100 hit/hari.
- **Mobile Flutter (`flutter test`):** Gunakan **`mocktail`** untuk me-*mock* `Repository`/`DataSource`/`BLoC` bersama berkas fixture JSON terpusat di `mobile/test/fixtures/` yang 100% sinkron terhadap `docs/api/openapi.json` (sukses, kosong, `422`, `401/403`, serta *Pending/Settlement/Expired/Failed*).

### 4. 🚑 PENANGANAN ERROR (DIRECT SOLUTION)
- Jika tes yang sudah ditulis dijalankan oleh pengguna dan mengalami *error* konfigurasi/teknis, AI **WAJIB langsung menyodorkan kode perbaikan/jawaban yang benar**.
- Dilarang memberikan jawaban berteka-teki (*Socratic Method/Hint*). AI harus langsung menjadi asisten *pair-programming* yang memberikan solusi presisi agar developer bisa kembali fokus pada *flow*.

### 5. SIKLUS PENUTUPAN `/tdd`
Setelah skenario tes ditulis dan dikonfirmasi gagal (*Red*) karena belum ada implementasinya:
1. AI merayakan status merah tersebut.
2. AI **WAJIB BERHENTI** bekerja dan memberikan pancingan *Action Hook*: *"Semua spesifikasi tes telah dirancang dan sukses menghasilkan pesan Error (Red). Ketik `/execute` untuk beralih ke fase implementasi agar kita bisa menghijaukannya (Green)!"*
