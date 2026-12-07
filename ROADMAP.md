# DEVELOPMENT ROADMAP — TUNAS MEKAR JAYA

> **Kompas Eksekusi & Urutan Kerja Tim (Kelompok 5 — D3 Teknik Informatika PNC)**  
> **Sumber Kebenaran Bisnis, Aktor, Aturan (`RULE-1`–`RULE-15`), `FR-1`–`FR-28`, & Fitur Ditunda (`Non-Goals`):** [PRD.md](./PRD.md)  
> **Sumber Kebenaran Arsitektur Teknis:** [.agents/rules/ARCHITECTURE.md](./.agents/rules/ARCHITECTURE.md)  
> **Sumber Kebenaran Visual & Token UI:** [.agents/rules/DESIGN.md](./.agents/rules/DESIGN.md)

---

## ⚡ Epik 0: Pra-Sprint & Bootstrap Lingkungan

> ⚡ Mode Bootstrap: Item di Epik 0 tidak perlu melalui SOP `/edeate`–`/audit`. Cukup minta AI mengeksekusinya langsung lalu commit ke `main` sebelum memulai Epik 1.

*(Pagar Ketat: Epik 0 HANYA memuat setup alat, kontrak awal, dan konstitusi visual — 0 fitur bisnis & 0 logika aplikasi).*

- [x] **E0-01** `[Manual/Setup]` Eksekusi [ONBOARDING.md](./ONBOARDING.md) di seluruh laptop tim (verifikasi Python 3.8+ stdlib, Flutter SDK, PHP 8.x & Composer, MySQL/MariaDB, serta konfigurasi 6 MCP/LSP lokal).
- [x] **E0-02** Setup baseline kontrak REST API `docs/api/openapi.json` sebagai jembatan skema tunggal `backend/` (CodeIgniter 4) ↔ `mobile/` (Flutter).
- [x] **E0-03** Kalibrasi final konstitusi visual [.agents/rules/DESIGN.md](./.agents/rules/DESIGN.md) & token referensi `docs/design/design-tokens.css` (*Clean Botanical Modern — Strict Zero AI-Slop*) serta ekspor manual 27 frame Figma ke Penpot via *Penpot Exporter*.
- [x] **E0-04** `[Manual/Setup]` Persiapan kredensial Sandbox pihak ketiga (Midtrans Sandbox, RajaOngkir Komerce API V2, & Firebase FCM) pada templat `.env.example` dan `.env` lokal yang diabaikan Git.

---

## 🧱 Epik 1: Fondasi Aplikasi & MVP Inti (*Foundational — Memblokir Epik 2+*)

> 🛡️ Mulai Epik 1–3, setiap item WAJIB masuk lewat `/edeate` (tautkan `(Issue #X)` di samping item) dan **hanya boleh dicentang `- [x]` setelah lulus `/audit` (*Hard-Block*)**.

- [x] **E1-S1** *(Blocking Prerequisite)* **[Covers: RULE-1, RULE-15]** — Inisialisasi kerangka monorepo Backend REST API + Mobile Client, standardisasi respons JSON & tema token awal, migrasi skema database inti, serta seeder akun default (`Owner`, `Staff`) dan sampel katalog tanaman. (Issue #1)
- [x] **E1-S2** *(Depends: E1-S1 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E1-S2](./docs/epics/e1-s2-auth-navigation.md))* **[Covers: FR-1, FR-2, FR-3, FR-4, RULE-10, RULE-11]** — Autentikasi JWT + rotasi *refresh token*, Splash Screen cek sesi otomatis, akses `Guest`, Login/Register/Lupa & Ubah Kata Sandi, serta pemisahan otomatis navigasi **Etalase 4 Tab** vs **Mode Admin Adaptif (`Staff`/`Owner`)**. *(Induk baru dicentang `[x]` setelah `E1-S2a` dan `E1-S2b` keduanya tuntas.)*
  - [x] **E1-S2a** *(Backend + OpenAPI)* — Autentikasi JWT, rotasi *refresh token* (*Strict Reuse Detection*), Lupa Sandi OTP, `AuthFilter`/`RoleFilter` RBAC, & kontrak `docs/api/openapi.json`. (Issue #3)
  - [x] **E1-S2b** *(Mobile Flutter — Depends: E1-S2a)* — Splash cek sesi, akses `Guest`, Login/Register/Lupa/Ubah Sandi, *Secure Storage*, Dio *single-flight auto-refresh*, & shell navigasi 4 Tab vs Mode Admin. (Issue #5)
- [x] **E1-S3** `[P]` *(Depends: E1-S2 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E1-S3](./docs/epics/e1-s3-profile-address-help.md))* **[Covers: FR-5, FR-6, FR-7, RULE-9]** — Manajemen Profil Pengguna, Buku Alamat Multi-Lokasi (hierarki Provinsi → Kota → Kecamatan berbasis *cache* wilayah RajaOngkir Komerce V2 + *handling notes*), serta Halaman Bantuan (FAQ + tautan WhatsApp Toko).
  - [x] **E1-S3a** *(Backend + OpenAPI)* — REST API Profil, *Cache* Wilayah RajaOngkir V2 (`region_cache`), Buku Alamat Multi-Lokasi (`user_addresses` + *Single-Primary Atomik*), Info Bantuan Publik (`/store/help`), & kontrak `docs/api/openapi.json`. (Issue #8)
  - [x] **E1-S3b** *(Mobile Flutter — Depends: E1-S3a)* — Layar Edit Profil, Buku Alamat + Picker Wilayah + *Handling Notes*, & Halaman Bantuan (FAQ statis + WhatsApp Toko via `url_launcher`). (Issue #9)
- **🏁 Checkpoint Demo Epik 1:** Aplikasi Flutter sudah terhubung nyata ke REST API CodeIgniter 4 + MySQL; pengguna bisa membuka aplikasi sebagai `Guest`, mendaftar/login, mengelola profil & buku alamat berwilayah resmi, membuka Bantuan WhatsApp, serta akun `Staff`/`Owner` otomatis masuk ke kerangka Mode Admin terisolasi.

---

## 🛠️ Epik 2: Dapur Operasional & Mesin Transaksi Inti (*Riskiest Path First*)

- [x] **E2-S1** `[P]` *(Depends: E1-S2 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S1](./docs/epics/e2-s1-admin-catalog-management.md))* **[Covers: FR-22, RULE-11, RULE-12, RULE-15]** — **Dapur Admin — Manajemen Katalog, Stok & Kategori (`Staff` & `Owner`):** CRUD produk & kategori, unggah foto langsung dari kamera/galeri, input spesifikasi biologis & penanda `butuh_kemasan_protektif`, serta arsip ***Soft Delete***.
  - [x] **E2-S1a** *(Backend + OpenAPI)* — REST API Admin Kategori, Produk, Stok, Upload/Hapus Foto Produk (`multipart/form-data`), Arsip *Soft Delete* & *Restore*, RBAC `role:staff,owner`, & kontrak `docs/api/openapi.json`. (Issue #10)
  - [x] **E2-S1b** *(Mobile Flutter — Depends: E2-S1a)* — Layar Mode Admin Flutter (`Staff`/`Owner`) untuk Kelola Kategori, Daftar Katalog + Filter/Stok Menipis, Form Produk + Spesifikasi Biologis + Kamera/Galeri, & Arsip/*Restore*. (Issue #11)
- [x] **E2-S2** `[P]` *(Depends: E1-S2 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S2](./docs/epics/e2-s2-admin-dashboard-settings-staff.md))* **[Covers: FR-22, FR-25, RULE-4, RULE-11]** — **Dapur Admin — Dashboard Operasional, Pengaturan Toko & Akun Karyawan (`Owner`):** Ringkasan pesanan harian & stok menipis, konfigurasi *origin* pengiriman RajaOngkir & tarif Biaya Kemasan Protektif, serta manajemen akun `Staff` eksklusif `Owner`.
  - [x] **E2-S2a** *(Backend + OpenAPI)* — REST API Dashboard Operasional (`Staff`/`Owner`), Pengaturan Toko (`Owner`), & Manajemen Akun `Staff` (`Owner` + *instant session revocation*), & kontrak `docs/api/openapi.json`. (Issue #14)
  - [x] **E2-S2b** *(Mobile Flutter — Depends: E2-S2a)* — Dashboard Operasional nyata di Mode Admin + layar Pengaturan Toko & Kelola Akun Karyawan eksklusif `Owner`. (Issue #15)
- [x] **E2-S3** `[P]` *(Depends: E2-S1 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S3](./docs/epics/e2-s3-storefront-catalog-favorites.md))* **[Covers: FR-8, FR-9, FR-10, FR-11, RULE-1, RULE-10, RULE-15]** — **Etalase — Beranda, Eksplorasi Terpadu, Detail Produk & Favorit:** Beranda, 1 layar Eksplorasi/Hasil Pencarian (riwayat cari, kata kunci populer, bar Urutkan, *Bottom Sheet* Filter), Detail Produk (spesifikasi biologis & tips perawatan awal), serta tab Favorit.
  - [x] **E2-S3a** *(Backend + Migrasi `favorites` + OpenAPI)* — REST API Etalase Publik (`categories`, `products`, `highlights`, `detail`), Filter/Urutkan, & Favorit `Customer`, & kontrak `docs/api/openapi.json`. (Issue #18)
  - [x] **E2-S3b** *(Mobile Flutter — Depends: E2-S3a)* — Beranda nyata, Eksplorasi Terpadu (Riwayat/Populer/Urutkan/Filter), Detail Produk (Spesifikasi Biologis & Perawatan), & Tab Favorit. (Issue #19)
- [x] **E2-S4** *(Depends: E1-S3, E2-S2, E2-S3 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S4](./docs/epics/e2-s4-cart-checkout-shipping.md))* **[Covers: FR-12, FR-13, FR-14, FR-15, RULE-3, RULE-4, RULE-5]** — **Keranjang Parsial & Checkout 1 Layar + API Cek Ongkir *(Riskiest Path #1)*:** Keranjang dengan *Checkbox* parsial, tombol *Beli Sekarang*, Checkout 1 layar terpadu (*Pengiriman Ekspedisi* via RajaOngkir Komerce V2 tingkat Kecamatan + Biaya Kemasan Protektif per item tanaman vs *Ambil di Toko* Rp0, tanpa COD), dan penguncian stok atomik saat checkout.
  - [x] **E2-S4a** *(Backend + Migrasi `cart_items`/`orders`/`order_items` + OpenAPI)* — REST API Keranjang Parsial, Cek Ongkir RajaOngkir V2 tingkat Kecamatan + Biaya Kemasan Protektif, & Checkout 1 Layar + Kunci Stok Atomik (`SELECT ... FOR UPDATE`). (Issue #24)
  - [x] **E2-S4b** *(Mobile Flutter — Depends: E2-S4a)* — Layar Keranjang Belanja (*Checkbox* parsial, badge App Bar), koneksi `+ Keranjang` & `Beli Sekarang`, serta Checkout 1 Layar Terpadu (Ekspedisi vs Ambil di Toko). (Issue #26)
- [x] **E2-S5** *(Depends: E2-S4 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S5](./docs/epics/e2-s5-midtrans-payment-status.md))* **[Covers: FR-16, FR-17, RULE-2, RULE-6]** — **Pembayaran Midtrans Snap Sandbox & Layar Status *(Riskiest Path #2)*:** Penerbitan Snap Token (*expiry* seragam **1 jam**), integrasi Midtrans Snap di Flutter tanpa layar pilih metode ganda, serta layar *Menunggu Pembayaran* (*countdown*), *Pembayaran Berhasil*, dan *Pembayaran Gagal* (*recovery loop Ubah Metode*).
  - [x] **E2-S5a** *(Backend + `MidtransGatewayInterface` + OpenAPI)* — REST API Penerbitan Snap Token Midtrans Sandbox (idempoten, expiry sinkron `expires_at`), Detail Order + *Lazy Expiry Recovery*, & Sinkronisasi Status Pembayaran (`GET /orders/{id}`, `POST /orders/{id}/payment-token`, `POST /orders/{id}/payment-status/sync`). (Issue #28)
  - [x] **E2-S5b** *(Mobile Flutter — Depends: E2-S5a)* — Integrasi Midtrans Snap Sandbox di Flutter (tanpa layar pilih metode ganda) + Layar *Menunggu Pembayaran* (*countdown* 1 jam), *Pembayaran Berhasil*, & *Pembayaran Gagal* (*recovery loop Ubah Metode*). (Issue #30)
- [x] **E2-S6** *(Depends: E2-S5)* **[Covers: FR-18, RULE-5, RULE-6]** — **Otomasi `System`: Webhook Midtrans & *Auto-Cancel* 1 Jam *(Riskiest Path #3)*:** Endpoint *Webhook* terverifikasi `SHA-512` + *idempotency* untuk konfirmasi lunas/gagal otomatis, serta mekanisme *Auto-Cancel* pesanan melewati batas 1 jam beserta pengembalian stok otomatis. (Issue #32)
- [x] **E2-S7** `[P]` *(Depends: E2-S6 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S7](./docs/epics/e2-s7-orders-tracking-admin.md))* **[Covers: FR-19, FR-23, RULE-11]** — **Pelacakan *Pesanan Saya* Bertab & Proses Pesanan Admin:** 1 layar *Pesanan Saya* bertab status (*Belum Bayar | Diproses | Dikirim / Siap Diambil | Selesai | Dibatalkan*) dengan *Pesanan Diterima* & *Beli Lagi*; di Mode Admin (`Staff`/`Owner`): kelola pesanan masuk, ubah status proses, & input nomor resi.
  - [x] **E2-S7a** *(Backend + `OrderTrackingService` + `AdminOrderService` + OpenAPI)* — REST API *Pesanan Saya* Bertab, Konfirmasi Diterima, *Beli Lagi* (*Soft-Delete* aware), serta Kelola Pesanan Admin + Input Nomor Resi. (Issue #34)
  - [x] **E2-S7b** *(Mobile Flutter — Depends: E2-S7a)* — Layar *Pesanan Saya* 5 Tab Status + Detail Pesanan + *Pesanan Diterima* + *Beli Lagi*, & Mode Admin (`Staff`/`Owner`) Kelola Pesanan Masuk + Input Nomor Resi. (Issue #36)
- [x] **E2-S8** `[P]` *(Depends: E2-S7 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E2-S8](./docs/epics/e2-s8-order-cancellations-refunds.md))* **[Covers: FR-20, FR-21, FR-24, RULE-5, RULE-7, RULE-8, RULE-11]** — **Pembatalan Bertingkat & Pusat Persetujuan Refund (`Owner`):** Batal instan oleh `Customer` (`Belum Bayar`), pengajuan batal ber-alasan (`Diproses`), serta Pusat Persetujuan Pembatalan (pengembalian stok otomatis) & pembaruan status `Menunggu Refund ➔ Refund Selesai` eksklusif `Owner`.
  - [x] **E2-S8a** *(Backend + `OrderCancellationService` + `AdminOwnerCancellationController` + OpenAPI)* — REST API Pembatalan Bertingkat & Pusat Persetujuan Refund Eksklusif `Owner`. (Issue #38)
  - [x] **E2-S8b** *(Mobile Flutter — Depends: E2-S8a)* — Aksi Batal Instan / Ajukan Batal di `Customer`, status Refund, & Layar Pusat Persetujuan Batal/Refund eksklusif `Owner`. (Issue #41)
- **🏁 Checkpoint Demo Epik 2:** Seluruh alur belanja *end-to-end* (`UJ-1`–`UJ-4`) berjalan nyata tanpa data palsu: `Staff` menginput tanaman dari HP, `Customer` mencari/checkout 1 layar dengan ongkir RajaOngkir & kemasan protektif, melunasi via Midtrans Snap Sandbox + *Webhook* otomatis (atau *Auto-Cancel* 1 jam), melacak status pesanan bertab, hingga pengajuan batal & persetujuan *Refund* oleh `Owner`.

---

## 🚀 Epik 3: Pengayaan Etalase, Eksplorasi Fitur & Rilis (`/ship`)

- [x] **E3-S1** `[P]` *(Depends: E2-S7 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E3-S1](./docs/epics/e3-s1-fcm-notifications-inbox.md))* **[Covers: FR-26]** — **Push Notification Real-Time (FCM) & Kotak Masuk Notifikasi:** Registrasi *device token* perangkat, pengiriman notifikasi FCM otomatis setiap status bayar/kirim/siap ambil/batal/refund berubah, serta layar *Notification Inbox*.
  - [x] **E3-S1a** *(Backend + `FcmGatewayInterface` + OpenAPI)* — REST API Device Token FCM, Kotak Masuk Notifikasi, & Hook *Post-Commit* Transisi Pesanan. (Issue #43)
  - [x] **E3-S1b** *(Mobile Flutter — Depends: E3-S1a)* — Sinkronisasi Device Token, Badge Lonceng App Bar, Layar *Notification Inbox*, & Navigasi Detail Pesanan. (Issue #45)
- [x] **E3-S2** `[P]` *(Depends: E2-S7 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E3-S2](./docs/epics/e3-s2-reviews-photos-moderation.md))* **[Covers: FR-27, RULE-11, RULE-13]** — **Sistem Ulasan, Rating Bintang, Foto Testimoni & Moderasi (`Owner`):** Form *Tulis Ulasan* khusus pesanan `Selesai` (maks. 3 foto @2 MB + kompresi Flutter), agregasi rata-rata rating & daftar ulasan pada Katalog/Detail Produk, serta tombol *Sembunyikan (Moderasi)* eksklusif `Owner`.
  - [x] **E3-S2a** *(Backend + Migrasi `reviews`/`review_images` + OpenAPI)* — REST API Ulasan Berfoto, Agregasi Rating Atomik, & Moderasi *Sembunyikan* Eksklusif `Owner`. (Issue #47)
  - [x] **E3-S2b** *(Mobile Flutter — Depends: E3-S2a)* — Form *Tulis Ulasan* + Kompresi Foto, Rating/Ulasan Katalog & Detail Produk, serta Pantau/Moderasi Ulasan Admin. (Issue #49)
- [x] **E3-S3** `[P]` *(Depends: E2-S5 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E3-S3](./docs/epics/e3-s3-vouchers-recommendations.md))* **[Covers: FR-28, RULE-11, RULE-14]** — **Voucher Diskon *Non-Stackable* & Rekomendasi Produk Pelengkap:** CRUD Voucher Diskon eksklusif `Owner`, validasi & penerapan maksimal 1 kode voucher pada Checkout 1 layar (sinkron `gross_amount` Midtrans), serta blok *Rekomendasi Produk Pelengkap* (pupuk/pot/sekategori) di Beranda & Detail Produk.
  - [x] **E3-S3a** *(Backend + Migrasi `vouchers` & `orders.voucher_id` + OpenAPI)* — REST API CRUD Voucher `Owner`, Validasi & Kunci Kuota Atomik Checkout, Pemulihan Kuota Pembatalan, & Penguatan Rekomendasi Pelengkap. (Issue #51)
  - [x] **E3-S3b** *(Mobile Flutter — Depends: E3-S3a)* — Layar Kelola Voucher `Owner`, Input 1 Kode Voucher di Checkout 1 Layar sinkron Midtrans, & Penguatan Blok Rekomendasi Pelengkap. (Issue #53)
- [x] **E3-S4** `[P]` *(Depends: E2-S7 — Dipecah 2 sub-tiket; lihat [Prasasti Epik E3-S4](./docs/epics/e3-s4-owner-sales-reports.md))* **[Covers: FR-25, RULE-11]** — **Laporan Ringkas Penjualan (`Owner`):** Dashboard ringkasan omzet, total pesanan sukses, & filter periode khusus `Owner`.
  - [x] **E3-S4a** *(Backend + `OwnerSalesReportService` + Index `orders` + OpenAPI)* — REST API Laporan Ringkas Penjualan Eksklusif `Owner` berbasis batas hari WIB➔UTC, pemisahan omzet kotor/bersih/refund, top 5 produk terlaris, & tren harian. (Issue #55)
  - [x] **E3-S4b** *(Mobile Flutter — Depends: E3-S4a)* — Layar Laporan Ringkas Penjualan `Owner` (`/admin/owner/reports`) dengan filter periode preset/custom, ringkasan KPI, top produk terlaris, & tren harian. (Issue #57)
- [x] **E3-S5** *(Depends: E3-S1, E3-S2, E3-S3, E3-S4)* **[Covers: FR-1..FR-28, RULE-1..RULE-15]** — **Uji *End-to-End*, Hardening Rilis & Pembungkusan `/ship`:** Verifikasi seluruh skenario `UJ-1`–`UJ-5`, *secret hygiene* `.env`, generasi `CHANGELOG.md` SemVer, serta penyusunan *Cheat Sheet* Demo UAS. (Issue #59)
- **🏁 Checkpoint Demo Epik 3:** Aplikasi **Tunas Mekar Jaya v1.0.0** siap dipresentasikan pada demo UAS Januari secara utuh (lengkap dengan API Cek Ongkir, Midtrans Snap + Webhook, Push Notification FCM, Ulasan berfoto, Voucher Diskon, Laporan Penjualan, dan dokumentasi rilis profesional).

---

## 🤝 Execution Order & Parallel Team Strategy

1. **Fase Blocking (Kerja Bersama — Epik 0 & Epik 1 `E1-S1`–`E1-S2`):**  
   Seluruh tim Kelompok 5 (Sofyan, Fatih, Nabila) menuntaskan **Epik 0** lalu mengunci **`E1-S1` & `E1-S2`** terlebih dahulu agar fondasi monorepo, skema database inti, kontrak `docs/api/openapi.json`, dan autentikasi JWT/RBAC stabil sebelum memecah jalur paralel.
2. **Fase Paralel Gelombang 1 (Setelah `E1-S2` Hijau):**  
   Tim 3 orang dapat berjalan serempak pada cabang fitur terisolasi (`feature/issue-XX-...`) tanpa konflik berkas inti:
   - **Anggota A:** `E1-S3` (Profil, Buku Alamat Wilayah & Bantuan WA) ➔ lanjut ke **`E2-S4` ➔ `E2-S5` ➔ `E2-S6`** (*Riskiest Path:* Checkout, RajaOngkir, Midtrans Snap, Webhook & Auto-Cancel).
   - **Anggota B:** `E2-S1` (Dapur Katalog & Stok *Soft Delete*) ➔ lanjut ke `E2-S3` (Beranda, Eksplorasi, Detail & Favorit).
   - **Anggota C:** `E2-S2` (Dashboard Operasional, Setting Toko & Akun Staff) ➔ lanjut mendukung `E2-S7` & `E2-S8` (Siklus Pesanan, Resi, Pembatalan & Refund) setelah `E2-S6` hijau.
3. **Fase Paralel Gelombang 2 (Epik 3 — Setelah `E2-S7` Hijau):**  
   Keempat story pengayaan bertanda `[P]` (**`E3-S1` FCM**, **`E3-S2` Ulasan + Foto**, **`E3-S3` Voucher & Rekomendasi**, dan **`E3-S4` Laporan Penjualan**) sepenuhnya independen dan dapat dibagi merata antar 3 anggota tim sebelum berkumpul di **`E3-S5` (`/ship`)**.
