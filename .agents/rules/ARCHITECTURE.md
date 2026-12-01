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
<!-- ADR_LOG_END -->



