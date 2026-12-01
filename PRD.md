---
title: "PRD — Tunas Mekar Jaya"
template: prd
version: 1.1.0
status: active
created: "2026-11-28"
updated: "2026-11-28"
---

# PRD — Tunas Mekar Jaya

## Table of Contents
1. [Document Purpose](#document-purpose)
2. [Vision](#vision)
3. [Users and Journeys](#users-and-journeys)
4. [Glossary](#glossary)
5. [Rules](#rules)
6. [Features and Requirements](#features-and-requirements)
7. [Non-Goals](#non-goals)
8. [MVP Scope](#mvp-scope)
9. [Experience and Platform](#experience-and-platform)
10. [Integrations and Operations](#integrations-and-operations)
11. [Decisions](#decisions)
12. [Open Questions](#open-questions)
13. [Business Decision & Revision Log (BDR)](#business-decision--revision-log-bdr)

---

## Document Purpose

Dokumen ini menjadi **sumber kebenaran tunggal (*Single Source of Truth*)** untuk spesifikasi produk, aktor, alur pengguna, dan aturan bisnis aplikasi mobile commerce **Tunas Mekar Jaya**. Pembaca utamanya adalah anggota tim **Kelompok 5** (Muhammad Fatih Abdul Aziz, Nabila Islami Cinta Widianti, Sofyan Yunus Rohman), Dosen Pengampu (**Muhammad Abdul Muin, M.Kom.**), serta AI Agent saat menjalankan pipeline `/edeate`, `/grill-me`, `/plan`, `/prototype`, dan `/audit`.

Dokumen ini dibangun berdasarkan laporan desain awal [LaporanUTS_Kelompok5_Revisi.docx](./LaporanUTS_Kelompok5_Revisi.docx) (termasuk prototipe Figma `WireframeKelompok5`) serta seluruh kesepakatan arsitektur dan revisi UX dari sesi `/forge-constitution` Tahap 1–2.

**Delegasi Dokumen FORGE Lain (Anti-Duplikasi):**
- **Peta Jalan Pengembangan & Epik:** Didelegasikan ke [DEVELOPMENT_ROADMAP.md](./DEVELOPMENT_ROADMAP.md).
- **Arsitektur Teknis & Struktur Kode:** Didelegasikan ke `.agents/rules/ARCHITECTURE.md` *(akan dicetak pada Tahap 5)*.
- **Sistem Desain Visual & Token UI:** Didelegasikan ke `.agents/rules/DESIGN.md` *(akan dicetak pada Tahap 5)*.

---

## Vision

**Tunas Mekar Jaya** (*"Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya"*) adalah aplikasi *mobile commerce* vertikal *single-store* khusus florikultura dan agribisnis retail. Aplikasi ini dirancang untuk menjembatani pelaku usaha kios tanaman lokal dengan konsumen pecinta tanaman—baik pemula (*hobbyist*) maupun kolektor—dalam satu ekosistem belanja yang serapi marketplace populer.

Berbeda dari komoditas pabrikan, tanaman hias merupakan **komoditas biologis hidup (*perishable living goods*)** yang menuntut transparansi spesifikasi fisik (ukuran pot, kondisi daun, media tanam, tips perawatan), keamanan logistik khusus (pemisahan tegas antara pengiriman ekspedisi dengan kemasan protektif melawan penjemputan mandiri di gerai), kalkulasi ongkos kirim yang jelas, serta umpan balik status pembayaran dan pengiriman secara pasti guna menghilangkan kecemasan purnabeli (*post-purchase anxiety*). Di sisi pengelola toko, aplikasi menyediakan mode admin terpadu agar `Staff` dan `Owner` dapat mengoperasikan katalog, stok, pesanan, pembatalan, hingga laporan penjualan secara terstruktur tanpa rekapitulasi manual.

---

## Users and Journeys

### Daftar Aktor & Batas Audiens

| Aktor | Peran Utama & Batas Wewenang |
| :--- | :--- |
| **`Guest`** | Pengunjung belum login; bebas menjelajahi Beranda, Eksplorasi/Pencarian, Filter/Urutkan, Detail Produk, dan Ulasan. Diarahkan autentikasi saat melakukan aksi transaksional. |
| **`Customer`** | Pembeli terdaftar; mengelola profil, buku alamat, favorit, keranjang, checkout, pembayaran online, pelacakan pesanan, pembatalan, pembelian ulang, serta ulasan berfoto pada pesanan selesai. |
| **`Staff`** | Karyawan operasional toko pada Mode Admin Flutter; mengelola katalog & stok tanaman (*Soft Delete*), memproses pesanan masuk, menginput nomor resi, dan memantau ulasan. |
| **`Owner`** | Pemilik toko (*Super Admin*) pada Mode Admin Flutter; memegang seluruh akses `Staff` ditambah manajemen akun `Staff`, pengaturan toko (*origin* ongkir & biaya kemasan), persetujuan final pembatalan & update status Refund, CRUD Voucher Diskon, moderasi sembunyikan ulasan, serta Laporan Ringkas Penjualan. |
| **`System`** | Aktor otomatis di sisi Backend; mengunci/mengembalikan stok, memproses **Webhook Midtrans** untuk pembaruan status bayar otomatis, menjalankan **Auto-Cancel** pesanan kedaluwarsa, menghitung agregasi rating/kuota voucher, dan memicu pengiriman notifikasi FCM. |

**Non-Users (Di Luar Batas Sistem):**
- **Pembeli *Walk-In* Tunai di Outlet Fisik:** Pelanggan yang datang langsung membeli secara tunai di gerai fisik tanpa melalui aplikasi (berlangsung di luar sistem; bukan aplikasi kasir POS).
- **Penjual / Toko Eksternal:** Pihak luar yang ingin membuka lapak sendiri (sistem ini adalah *single-store* khusus Tunas Mekar Jaya).

### Diagram Alur Bisnis *End-to-End*

```mermaid
flowchart LR
    G["Guest / Customer"] --> E["Eksplorasi & Detail Produk"]
    E --> C["Keranjang / Beli Sekarang"]
    C --> CO["Checkout 1 Layar + Kunci Stok"]
    CO --> M{"Metode Pengantaran"}
    M -- "Ekspedisi" --> RO["API Cek Ongkir + Kemasan Protektif"]
    M -- "Ambil di Toko" --> PG["Midtrans Snap Sandbox"]
    RO --> PG
    PG --> WH{"Webhook & Timer System"}
    WH -- "Lunas" --> PR["Diproses Toko (Staff/Owner)"]
    WH -- "Gagal" --> REC["Pembayaran Gagal -> Ubah Metode"]
    REC --> PG
    WH -- "Expired / Batal Instan" --> CXL["Auto-Cancel & Stok Kembali"]
    PR -- "Kirim / Siap Diambil" --> DL["Dikirim + Resi / Siap Diambil (+ FCM)"]
    DL -- "Konfirmasi Terima" --> FIN["Selesai -> Ulasan + Foto / Beli Lagi"]
    PR -- "Ajukan Batal" --> OWN["Owner Setuju -> Menunggu Refund -> Refund Selesai"]
```

### User Journeys (`UJ-N`)

- **`UJ-1` — Rina membeli tanaman hias dengan pengiriman ekspedisi dan menulis ulasan.**  
  Rina, pecinta tanaman pemula yang baru pertama kali membuka aplikasi, melihat Splash Screen otomatis lalu langsung masuk ke Beranda sebagai `Guest`. Ia menggunakan halaman Eksplorasi untuk menyaring berdasarkan jenis media tanam dan rentang harga, lalu membuka Detail Produk untuk mengecek ukuran pot, kondisi daun, dan tips perawatan awal. Saat menekan `+ Keranjang`, aplikasi memintanya Login/Register sebagai `Customer`; setelah masuk, ia mencentang item di Keranjang dan menuju Checkout 1 layar, memilih alamat tersimpan beserta *handling notes*, memilih **Pengiriman Ekspedisi** dengan tarif *real-time* dari API Cek Ongkir plus biaya kemasan protektif, memasukkan kode voucher, lalu melunasi lewat **Midtrans Snap Sandbox**. Begitu `System` menerima Webhook lunas, Rina memantau progres di tab `Pesanan Saya` (serta notifikasi FCM) hingga paket tiba, menekan *Pesanan Diterima*, lalu mengirim ulasan bintang beserta foto kondisi tanaman.  
  *Edge case:* Jika pembayaran gagal, Rina menekan tombol *Ubah Metode* di layar Pembayaran Gagal untuk memilih metode lain di Midtrans Snap tanpa mengulang input alamat atau keranjang.  
  *Realized by:* `FR-1`, `FR-2`, `FR-5`, `FR-8`, `FR-9`, `FR-10`, `FR-12`, `FR-13`, `FR-14`, `FR-16`, `FR-17`, `FR-18`, `FR-19`, `FR-26`, `FR-27`, `FR-28`.

- **`UJ-2` — Budi membeli tanaman pot besar dengan metode Ambil di Toko (*In-Store Pick-up*).**  
  Budi, kolektor tanaman yang tinggal dekat gerai Tunas Mekar Jaya dan sudah login sebagai `Customer`, khawatir tanaman berdaun rimbun patah jika dikirim kurir ekspedisi. Dari Detail Produk, ia menekan tombol `Beli Sekarang` untuk langsung masuk ke Checkout 1 layar bagi item tersebut tanpa mengganggu isi keranjangnya. Ia memilih metode **Ambil di Toko**, sehingga pemilihan kurir ekspedisi otomatis dilewati dan ongkir menjadi Rp0, lalu tetap melunasi pesanan melalui **Midtrans Snap Sandbox** agar tanamannya di-*booking*. Setelah `Staff` mengubah status menjadi *Siap Diambil* dan notifikasi FCM masuk, Budi datang ke gerai mengambil tanaman lalu mengonfirmasi pesanan selesai.  
  *Realized by:* `FR-12`, `FR-13`, `FR-15`, `FR-16`, `FR-17`, `FR-19`, `FR-23`, `FR-26`.

- **`UJ-3` — Sari membatalkan pesanan yang sudah lunas dan Pak Hendra (`Owner`) memproses persetujuan & refund.**  
  Sari (`Customer`) baru saja melunasi pesanan (status `Diproses Toko`), tetapi ia salah memilih alamat tujuan dan ingin membatalkannya. Karena pesanan sudah lunas dan sedang diproses, ia membuka detail pesanan di tab `Pesanan Saya` lalu menekan *Ajukan Pembatalan* beserta alasannya. Pak Hendra (`Owner`) membuka Pusat Persetujuan Pembatalan di Mode Admin, menyetujui pengajuan tersebut, mengembalikan stok secara otomatis, lalu memproses pengembalian dana melalui Dashboard Midtrans dan memperbarui status pesanan dari `Menunggu Refund` menjadi `Refund Selesai` agar Sari mendapat kepastian.  
  *Edge case:* Jika pesanan Sari masih berstatus `Belum Bayar`, ia dapat membatalkan secara instan tanpa persetujuan `Owner`, dan stok langsung kembali.  
  *Realized by:* `FR-19`, `FR-20`, `FR-21`, `FR-24`, `FR-26`.

- **`UJ-4` — Dimas (`Staff`) memperbarui katalog tanaman dan memproses pengiriman pesanan.**  
  Dimas, karyawan kios Tunas Mekar Jaya, login di aplikasi Flutter menggunakan akun ber-role `staff` dan langsung diarahkan ke Mode Admin Operasional (terisolasi dari menu sensitif `Owner`). Ia memeriksa Dashboard Operasional untuk melihat pesanan baru dan stok menipis, menambahkan tanaman baru lengkap dengan foto langsung dari kamera HP serta spesifikasi biologisnya, mengarsipkan (*Soft Delete*) varian lama yang sudah tidak dijual, lalu memproses pesanan lunas dengan memperbarui status ke `Sedang Dikirim` beserta nomor resi kurir.  
  *Realized by:* `FR-3`, `FR-22`, `FR-23`.

- **`UJ-5` — Pak Hendra (`Owner`) mengelola pengaturan toko, karyawan, promo, moderasi ulasan, & laporan penjualan.**  
  Pak Hendra login sebagai `owner` pada aplikasi Flutter yang sama dan mendapatkan seluruh menu `Staff` ditambah modul khusus `Owner`. Ia mengatur kota asal pengiriman toko (*origin* API Ongkir) dan tarif biaya kemasan protektif, mendaftarkan akun karyawan baru, menerbitkan Kode Voucher Diskon dengan kuota dan masa berlaku, menyembunyikan ulasan spam yang tidak pantas, serta meninjau Laporan Ringkas Penjualan periode berjalan.  
  *Realized by:* `FR-3`, `FR-24`, `FR-25`, `FR-27`, `FR-28`.

---

## Glossary

- **Komoditas Biologis Hidup (*Perishable Living Goods*):** Produk tanaman hias, bunga potong, dan bibit vegetatif yang memiliki variasi fisik alami (ukuran pot, kondisi daun, media tanam) serta rentan rusak/layu selama pengiriman.
- **Single-Store Rasa Marketplace:** Model bisnis dengan satu penjual tunggal (**Tunas Mekar Jaya**) yang menyajikan pengalaman belanja, pencarian, checkout 1 layar, dan pelacakan setara marketplace populer.
- **Pesanan Online vs Pembelian *Walk-In* Outlet:** *Pesanan Online* adalah pemesanan yang dibuat melalui aplikasi (wajib melalui Midtrans Snap Sandbox); *Pembelian Walk-In* adalah transaksi tunai langsung di gerai fisik di luar sistem.
- **Pengiriman Ekspedisi:** Metode pemenuhan pesanan menggunakan kurir logistik pihak ketiga dengan tarif *real-time* dari API Cek Ongkir serta tambahan **Biaya Kemasan Protektif**.
- **Ambil di Toko (*In-Store Pick-up*):** Metode pemenuhan pesanan di mana pembeli memesan dan melunasi lewat aplikasi, lalu mengambil langsung tanaman di gerai fisik Tunas Mekar Jaya tanpa kurir ekspedisi.
- **Biaya Kemasan Protektif (*Special Handling Fee*):** Biaya pengemasan khusus tanaman hidup (seperti penyangga batang, media lembap pelindung akar, dan kardus pelindung) yang dikonfigurasi oleh `Owner` dan ditampilkan transparan di ringkasan checkout.
- ***Handling Notes*:** Catatan penanganan khusus dari pembeli pada alamat/checkout (mis. instruksi letak teduh atau peringatan paket tanaman hidup untuk kurir).
- **Penguncian Stok (*Stock Reservation*):** Mekanisme pengurangan stok yang terjadi saat pesanan resmi dibuat (Checkout) dan pengembalian otomatis jika pembayaran gagal permanen, kedaluwarsa, atau dibatalkan.
- **Mode Sandbox Payment Gateway:** Lingkungan resmi gratis dari Midtrans untuk menguji alur transaksi VA/QRIS/e-Wallet dan *Webhook* secara nyata tanpa penarikan uang rupiah asli.
- ***Webhook* Midtrans:** Panggilan balik HTTP otomatis dari server Midtrans ke Backend CodeIgniter 4 untuk mengonfirmasi perubahan status transaksi (`settlement`, `expire`, `cancel`, `deny`).
- ***Auto-Cancel*:** Pembatalan pesanan secara otomatis oleh `System` beserta pengembalian stok ketika batas waktu *countdown* pembayaran habis.
- ***Soft Delete* (Arsip Produk):** Penonaktifan produk dari etalase publik tanpa menghapus baris data fisiknya di database agar riwayat transaksi dan ulasan lama tetap valid.
- **Mode Admin Adaptif:** Antarmuka khusus `Staff` dan `Owner` yang tertanam di dalam aplikasi Flutter yang sama dan muncul otomatis sesuai role akun saat login.
- ***Clean Botanical Modern (Zero AI-Slop)*:** Arah visual resmi yang setia pada logo & Design System UTS serta melarang penambahan *badge*, emoji, atau catatan kaki dekoratif yang tidak memiliki fungsi transaksi maupun informasi biologis nyata.

---

## Rules

- **`RULE-1` (Model Toko Tunggal):** Seluruh katalog produk dan pemenuhan pesanan berasal dari satu toko tunggal (**Tunas Mekar Jaya**); sistem tidak mendukung pendaftaran penjual eksternal.
- **`RULE-2` (Satu Pintu Pembayaran Online — Sandbox):** Seluruh pemesanan melalui sistem wajib dibayar secara digital melalui **Midtrans Snap Sandbox** (termasuk metode *Ambil di Toko*). Transaksi tunai *walk-in* di outlet berjalan di luar sistem.
- **`RULE-3` (Larangan COD Kurir Ekspedisi):** Opsi pembayaran COD tidak disediakan pada aplikasi guna mencegah risiko kematian tanaman hidup saat paket ditolak dan diretur ekspedisi.
- **`RULE-4` (Pemisahan Logistik Ekspedisi vs Ambil di Toko):** Checkout wajib memisahkan **Pengiriman Ekspedisi** (menghitung ongkir *real-time* dari **RajaOngkir Komerce API V2** hingga tingkat **Kecamatan** dengan *cache* data wilayah di MySQL CI4, ditambah **Biaya Kemasan Protektif** per item produk bertanda `butuh_kemasan_protektif = true`—sementara produk non-tanaman seperti pupuk/pot biasa Rp0) dengan **Ambil di Toko** (tanpa pilih kurir ekspedisi, ongkir Rp0, dan biaya kemasan protektif Rp0).
- **`RULE-5` (Penguncian & Pengembalian Stok):** Stok produk hanya berkurang saat pesanan Checkout dibuat (tidak berkurang saat masuk keranjang), dan wajib dikembalikan otomatis oleh `System` jika pesanan dibatalkan atau pembayaran *expired*.
- **`RULE-6` (Otomasi Pembayaran & *Auto-Cancel* 1 Jam):** Status pembayaran lunas/gagal wajib diverifikasi otomatis oleh `System` melalui **Webhook Midtrans** (dengan validasi *signature*); batas waktu *countdown* pembayaran ditetapkan **seragam 1 jam** (disinkronkan pada parameter `expiry` Midtrans Snap), dan pesanan `Belum Bayar` yang melewatinya otomatis dibatalkan (*auto-cancel*) dengan pengembalian stok.
- **`RULE-7` (Aturan Pembatalan Bertingkat):** Pesanan berstatus `Belum Bayar` dapat dibatalkan instan oleh `Customer`; pesanan lunas berstatus `Diproses Toko` hanya dapat diajukan pembatalan dan wajib menunggu persetujuan `Owner`; pesanan yang sudah masuk tahap `Sedang Dikirim`, `Siap Diambil`, atau `Selesai` tidak dapat dibatalkan sepihak oleh `Customer`.
- **`RULE-8` (Mekanisme Refund Tanpa Dompet Internal):** Pengembalian dana atas pesanan lunas yang disetujui batal diproses oleh `Owner` via Dashboard Payment Gateway / manual di luar dompet internal aplikasi, dan statusnya dicatat eksplisit pada pesanan: `Menunggu Refund` ➔ `Refund Selesai`.
- **`RULE-9` (Penanganan Keluhan Pasca-Terima):** Keluhan atas kondisi tanaman setelah pesanan diterima ditangani melalui Halaman Bantuan (FAQ + tautan WhatsApp Toko), bukan melalui fitur sengketa/retur *in-app*.
- **`RULE-10` (Batas Akses `Guest`):** `Guest` diizinkan melihat Beranda, Eksplorasi/Filter/Urutkan, Detail Produk, dan Ulasan; setiap aksi penambahan ke Keranjang, Beli Sekarang, Favorit, Checkout, dan akses Pesanan/Profil wajib meminta autentikasi terlebih dahulu.
- **`RULE-11` (Isolasi Otoritas RBAC `Staff` vs `Owner`):** `Staff` hanya boleh mengakses operasional katalog/stok, proses pesanan/resi, dan baca ulasan; manajemen akun karyawan, pengaturan toko (*origin* & biaya kemasan), persetujuan pembatalan & update Refund, CRUD Voucher Diskon, moderasi sembunyikan ulasan, serta Laporan Ringkas Penjualan bersifat **eksklusif `Owner`** dan wajib ditegakkan di sisi Backend API.
- **`RULE-12` (Integritas Riwayat via *Soft Delete*):** Penghapusan produk oleh `Staff`/`Owner` wajib menggunakan *Soft Delete* (Arsipkan/Nonaktifkan) agar relasi riwayat pesanan dan ulasan tetap terjaga.
- **`RULE-13` (Integritas Ulasan, Batas Foto & Moderasi):** Hanya `Customer` yang memiliki pesanan berstatus `Selesai` yang boleh mengirim ulasan untuk produk pada pesanan tersebut, dengan batas **maksimal 3 foto per item** dan **maksimal 2 MB per foto** (format JPG/PNG/WebP + kompresi otomatis di Flutter sebelum unggah); `Owner` berhak menyembunyikan (*hide*) ulasan yang tidak pantas dari tampilan publik.
- **`RULE-14` (Voucher *Non-Stackable* & Sinkronisasi Payment Gateway):** Kode Voucher Diskon bersifat ***non-stackable*** (**maksimal 1 kode voucher per transaksi Checkout**); validasi status aktif, masa berlaku, minimal belanja, kuota, serta perhitungan potongan harga wajib dieksekusi di Backend sebelum menerbitkan Snap Token Midtrans sehingga total tagihan di aplikasi dan di Midtrans selalu identik.
- **`RULE-15` (Kepatuhan Visual *Zero AI-Slop*):** Seluruh antarmuka wajib mempertahankan *Light Mode* bersih sesuai identitas logo/UTS dan melarang *badge*, emoji, atau *footnote* dekoratif tanpa fungsi transaksi/biologis *(aturan detail merujuk `.agents/rules/DESIGN.md`)*.

---

## Features and Requirements

### 1. Autentikasi, Sesi & Pemisahan Mode Role *(Realizes `UJ-1`, `UJ-4`, `UJ-5`)*
- **`FR-1`:** `Guest` dapat langsung masuk ke Beranda setelah Splash Screen otomatis (1–2 detik) tanpa tombol penghambat apabila belum memiliki sesi aktif.
- **`FR-2`:** `Guest` dapat melakukan Registrasi akun baru (`Customer`), Login, dan pemulihan/reset kata sandi, lalu kembali melanjutkan alur belanja yang sebelumnya tertunda.
- **`FR-3`:** `System` dapat mendeteksi role akun yang berhasil login (`customer`, `staff`, atau `owner`) dan mengarahkan otomatis ke antarmuka **Etalase Pembeli** atau **Mode Admin Adaptif** dengan hak akses menu sesuai RBAC (`RULE-11`).
- **`FR-4`:** `Customer`, `Staff`, dan `Owner` dapat mengubah kata sandi akunnya dan melakukan Logout dengan penghapusan sesi/token lokal secara aman.

### 2. Profil, Buku Alamat Terintegrasi Wilayah & Bantuan *(Realizes `UJ-1`, `UJ-2`)*
- **`FR-5`:** `Customer` dapat memperbarui biodata profil diri di halaman Akun.
- **`FR-6`:** `Customer` dapat menambah, mengedit, menghapus, dan menetapkan alamat utama pada Buku Alamat yang dilengkapi pemilihan wilayah resmi (Provinsi, Kota, Kecamatan untuk integrasi API Cek Ongkir), nama penerima, nomor kontak, dan *handling notes*.
- **`FR-7`:** `Guest` dan `Customer` dapat mengakses Halaman Bantuan yang memuat daftar FAQ serta tombol aksi langsung menuju WhatsApp Toko (`RULE-9`).

### 3. Eksplorasi Katalog, Pencarian Terpadu & Favorit *(Realizes `UJ-1`)*
- **`FR-8`:** `Guest` dan `Customer` dapat menelusuri Beranda yang memuat kolom pencarian global, kategori tanaman horizontal, produk terpopuler, serta blok **Rekomendasi Produk Pelengkap** (pupuk/pot/sekategori).
- **`FR-9`:** `Guest` dan `Customer` dapat mencari produk dengan riwayat pencarian terakhir & kata kunci populer, lalu meninjau hasil pada **1 halaman Eksplorasi/Hasil Pencarian terpadu** yang dilengkapi bar **Urutkan** (*Terbaru, Terlaris, Harga Terendah, Harga Tertinggi*) serta *Bottom Sheet* **Filter Lanjutan** (kategori, jenis media tanam, rentang harga).
- **`FR-10`:** `Guest` dan `Customer` dapat melihat halaman Detail Produk yang menyajikan galeri foto, harga, stok tersedia, spesifikasi biologis (ukuran pot, kondisi daun, jenis media tanam, berat gram), panduan perawatan awal, rating & daftar ulasan pembeli, serta produk pelengkap terkait.
- **`FR-11`:** `Customer` dapat menambah dan menghapus produk dari daftar **Favorit (*Wishlist*)** yang dapat diakses dari tab bawah.

### 4. Keranjang Parsial, Checkout 1 Layar & Logistik Ganda *(Realizes `UJ-1`, `UJ-2`)*
- **`FR-12`:** `Customer` dapat memasukkan produk ke Keranjang Belanja (mengatur kuantitas `+`/`-`, menghapus item, serta mencentang sebagian atau seluruh item via ***Checkbox* parsial** untuk di-checkout) atau langsung menekan **`Beli Sekarang`** dari Detail Produk tanpa memengaruhi isi keranjang lain.
- **`FR-13`:** `Customer` dapat meninjau seluruh rincian pemesanan dalam **1 layar Checkout terpadu** (*pilih/ubah alamat*, *daftar tanaman & handling notes*, *pilihan metode pengantaran*, *pilihan kurir*, *kolom kode voucher*, dan *rincian biaya transparan*).
- **`FR-14`:** Apabila `Customer` memilih **Pengiriman Ekspedisi**, `System` dapat mengambil daftar layanan kurir, estimasi hari tiba, dan tarif ongkir *real-time* dari **RajaOngkir Komerce API V2** hingga tingkat **Kecamatan** (berbasis kota/kecamatan asal toko, tujuan pembeli, & total berat paket), serta menghitung **Biaya Kemasan Protektif** sebesar `tarif_kemasan_owner × jumlah item bertanda butuh_kemasan_protektif` secara transparan (`RULE-4`).
- **`FR-15`:** Apabila `Customer` memilih **Ambil di Toko (*In-Store Pick-up*)**, antarmuka melewati pemilihan kurir ekspedisi, menetapkan ongkir Rp0, dan tetap mengunci stok saat pesanan dibuat (`RULE-4`, `RULE-5`).

### 5. Pembayaran Midtrans Snap Sandbox & Otomasi Status *(Realizes `UJ-1`, `UJ-2`)*
- **`FR-16`:** Saat `Customer` mengonfirmasi Checkout, `System` mengunci stok (`RULE-5`), membuat pesanan berstatus `Belum Bayar`, dan menghasilkan Snap Token resmi dari **Midtrans Sandbox** untuk langsung ditampilkan pada tampilan Midtrans Snap di Flutter (tanpa layar pilih metode ganda di Flutter).
- **`FR-17`:** `Customer` dapat melihat layar status **Menunggu Pembayaran** (*countdown timer* & tombol *Bayar / Ubah Metode*), **Pembayaran Berhasil** (nomor pesanan resmi & tautan ke detail pesanan), serta **Pembayaran Gagal** (pesan jelas + tombol pemulihan *Ubah Metode* tanpa mengulang checkout).
- **`FR-18`:** `System` dapat menerima dan memverifikasi **Webhook Midtrans** untuk mengubah status pesanan secara otomatis (`Diproses Toko` saat lunas, `Gagal`/`Dibatalkan` + stok kembali saat ditolak/expired), serta menjalankan **Auto-Cancel** ketika batas waktu bayar habis (`RULE-6`).

### 6. Pelacakan Pesanan Bertab Status, Pembatalan & Refund *(Realizes `UJ-1`, `UJ-2`, `UJ-3`)*
- **`FR-19`:** `Customer` dapat memantau seluruh pesanan dalam **1 layar `Pesanan Saya` bertab status** (*Belum Bayar | Diproses | Dikirim / Siap Diambil | Selesai | Dibatalkan*), melihat detail rincian & nomor resi, mengonfirmasi *Pesanan Diterima*, serta menekan tombol **`Beli Lagi`** pada pesanan selesai.
- **`FR-20`:** `Customer` dapat membatalkan pesanan secara instan selama statusnya `Belum Bayar` (stok otomatis kembali), atau mengirim **Pengajuan Pembatalan** disertai alasan ketika statusnya `Diproses Toko` (`RULE-7`).
- **`FR-21`:** `Customer` dapat melihat status pemrosesan pengembalian dana (`Menunggu Refund` ➔ `Refund Selesai`) pada detail pesanan yang pembatalannya disetujui `Owner` (`RULE-8`).

### 7. Dapur Toko / Mode Admin Adaptif (`Staff` & `Owner`) *(Realizes `UJ-4`, `UJ-5`)*
- **`FR-22`:** `Staff` dan `Owner` dapat melihat Dashboard Operasional (ringkasan pesanan masuk hari ini, pesanan menunggu diproses, & daftar produk dengan stok menipis) serta mengelola katalog & kategori produk (tambah/edit, unggah foto dari kamera/galeri, atur stok, penanda `butuh_kemasan_protektif`, & spesifikasi biologis, serta **Arsipkan / *Soft Delete*** per `RULE-12`).
- **`FR-23`:** `Staff` dan `Owner` dapat mengelola Pesanan Masuk dalam tampilan bertab status, memperbarui progres pesanan (`Diproses Toko` ➔ `Sedang Dikirim` beserta input nomor resi, atau `Siap Diambil` ➔ `Selesai`), serta memantau daftar ulasan pembeli masuk.
- **`FR-24`:** Khusus `Owner` dapat meninjau, menyetujui, atau menolak Pengajuan Pembatalan dari `Customer` (dengan pengembalian stok otomatis saat disetujui) serta memperbarui status Refund (`Menunggu Refund` ➔ `Refund Selesai`) (`RULE-7`, `RULE-8`, `RULE-11`).
- **`FR-25`:** Khusus `Owner` dapat mengelola akun karyawan (`Staff` — tambah/edit/nonaktifkan), mengatur Pengaturan Toko (*origin* pengiriman API Ongkir & tarif Biaya Kemasan Protektif), serta melihat **Laporan Ringkas Penjualan** (omzet & jumlah transaksi per periode) (`RULE-11`).

### 8. Pengayaan Etalase: Push Notification FCM, Ulasan & Voucher *(Realizes `UJ-1`, `UJ-3`, `UJ-5`)*
- **`FR-26`:** `System` dapat menyimpan *device token* FCM perangkat pengguna dan mengirimkan **Push Notification *real-time*** setiap kali status pembayaran, pengiriman/siap ambil, atau persetujuan pembatalan/refund berubah; pengguna juga dapat meninjau riwayatnya di halaman **Kotak Masuk Notifikasi**.
- **`FR-27`:** `Customer` dapat mengirimkan ulasan (rating bintang, komentar, & unggah **maksimal 3 foto, maks. 2 MB/foto** dengan kompresi otomatis di Flutter) khusus untuk item pada pesanan berstatus `Selesai`, `System` menghitung rata-rata rating produk, dan khusus `Owner` dapat menekan tombol **Sembunyikan (Moderasi)** pada ulasan spam/tidak pantas (`RULE-13`).
- **`FR-28`:** Khusus `Owner` dapat membuat, mengedit, dan menonaktifkan **Kode Voucher Diskon** (nominal/persen, minimal belanja, kuota, masa berlaku), dan `Customer` dapat menerapkan **maksimal 1 kode voucher (*non-stackable*)** pada Checkout 1 layar dengan verifikasi potongan di Backend sebelum pembayaran Midtrans (`RULE-14`).

### Inventaris Layar Terkunci (Hasil Fase 2.2)

- **Sisi Etalase Pembeli & `Guest` (Flutter — 4 Tab Bawah: `Beranda | Favorit | Pesanan | Akun` + App Bar Keranjang & Notifikasi):**
  1. Splash Screen (otomatis 1–2 detik)
  2. Login, Register, & Lupa/Ubah Kata Sandi
  3. Beranda (*Home Dashboard* + Rekomendasi Produk Pelengkap)
  4. Eksplorasi / Hasil Pencarian Terpadu (Riwayat & Kata Kunci Populer + Bar Urutkan + *Bottom Sheet* Filter)
  5. Daftar Favorit (*Wishlist*)
  6. Detail Produk (Spesifikasi Biologis, Tips Perawatan, Rating/Ulasan, `+ Keranjang` & `Beli Sekarang`)
  7. Keranjang Belanja (*Checkbox* Parsial & Subtotal)
  8. Checkout 1 Layar Terpadu (*Bottom Sheet* Pilih Alamat & Pilih Kurir Ekspedisi + Input Voucher)
  9. Tampilan Midtrans Snap Sandbox + Layar Status Pembayaran (*Menunggu / Berhasil / Gagal + Ubah Metode*)
  10. Pesanan Saya (1 Layar Bertab Status) + Detail Pesanan + Form Tulis Ulasan & Foto
  11. Kotak Masuk Notifikasi (*Notification Inbox*)
  12. Profil Pengguna, Kelola Buku Alamat (Wilayah + *Handling Notes*), & Halaman Bantuan (FAQ + WhatsApp)
- **Sisi Dapur / Mode Admin Adaptif (`Staff` & `Owner` di Flutter):**
  1. Dashboard Operasional (Pesanan Harian & Stok Menipis)
  2. Kelola Katalog & Stok Produk (Daftar + Form Tambah/Edit + Kamera/Galeri + Arsip/*Soft Delete*)
  3. Kelola Pesanan Masuk (Bertab Status) & Detail Proses + Input Resi
  4. Pantau Ulasan Pembeli *(+ tombol Sembunyikan khusus `Owner`)*
  5. Pusat Persetujuan Pembatalan & Status Refund *(eksklusif `Owner`)*
  6. Kelola Voucher Diskon *(eksklusif `Owner`)*
  7. Kelola Akun Karyawan *(eksklusif `Owner`)*
  8. Pengaturan Toko (*Origin* Ongkir & Biaya Kemasan) & Laporan Ringkas Penjualan *(eksklusif `Owner`)*

---

## Non-Goals

Agar tidak terjadi *scope creep* maupun penambahan fitur liar pada tahap `/edeate`, `/plan`, atau `/execute`, hal-hal berikut **secara eksplisit BUKAN bagian dari Tunas Mekar Jaya v1**:
1. **Multi-Vendor / Multi-Toko Marketplace:** Tidak ada fitur pendaftaran penjual luar, split ongkir antar-toko, atau sistem *escrow* pencairan saldo penjual.
2. **Pembayaran COD Kurir Ekspedisi:** Ditiadakan secara sadar demi keamanan biologis tanaman hidup (`RULE-3`).
3. **Sistem Kasir POS *Walk-In* Outlet:** Pembelian tunai langsung di kios fisik tidak dikelola dalam aplikasi ini (`RULE-2`).
4. **Dompet / Saldo Internal Aplikasi:** Refund tidak disimpan sebagai saldo *in-app* untuk menghindari kerumitan *ledger* keuangan (`RULE-8`).
5. **Sengketa Komplain / Retur *In-App*:** Keluhan pasca-terima diarahkan ke Bantuan / WhatsApp Toko (`RULE-9`).
6. **Rekomendasi Berbasis *Machine Learning*:** Rekomendasi pada v1 cukup berbasis relasi kategori/produk pelengkap berkebun, bukan model ML/AI kompleks.
7. **Mode Gelap (*Dark Mode*) & Dukungan Multi-Bahasa:** Tidak diimplementasikan pada rilis v1 demi fokus ketajaman *Light Mode* sesuai Design System UTS.

---

## MVP Scope

Rilis v1 menargetkan demo UAS (**Januari**) dengan strategi pembangunan bertahap (*Walking Skeleton* ➔ *Data-First Dapur & Transaksi Inti* ➔ *Pengayaan Fitur Eksplorasi*):

| Kategori | Ruang Lingkup | Keterangan |
| :--- | :--- | :--- |
| **In-Scope v1 — Inti (Epik 1–2)** | Fondasi Monorepo, Auth/RBAC (`Guest`, `Customer`, `Staff`, `Owner`, `System`), Buku Alamat Wilayah, FAQ+WA, Dapur Admin (`Staff`/`Owner`), Katalog+Filter/Sort, Favorit, Keranjang *Checkbox*, Checkout 1 Layar + API Cek Ongkir + Kemasan Protektif, Midtrans Snap Sandbox + Webhook + Auto-Cancel, *Pesanan Saya* Bertab + Pembatalan/Refund. | Tulang punggung wajib selesai 100% terlebih dahulu. |
| **In-Scope v1 — Pengayaan (Epik 3)** | Push Notification FCM + Inbox, Ulasan & Foto Testimoni (+ moderasi `Owner`), Voucher Diskon + Rekomendasi Produk Pelengkap, Laporan Ringkas Penjualan `Owner`. | Dikerjakan setelah Epik 1–2 stabil, memanfaatkan rentang waktu hingga Januari. |
| **Out-of-Scope / Ditunda ke v2** | Dark Mode & Multi-Bahasa, Sengketa Retur *In-App*, COD Kurir Ekspedisi, POS Kasir *Walk-In*. | Dieliminasi/ditunda demi fokus kualitas rilis v1 dan karakteristik tanaman hidup. |

*(Rincian eksekusi berbasis kotak centang per Epik merujuk ke [DEVELOPMENT_ROADMAP.md](./DEVELOPMENT_ROADMAP.md)).*

---

## Experience and Platform

- **Platform:** Satu aplikasi mobile **Flutter (Dart)** untuk seluruh aktor manusia (`Guest`, `Customer`, `Staff`, `Owner`) yang terhubung ke satu Backend **CodeIgniter 4 (PHP 8.x) murni REST API + MySQL/MariaDB** di dalam struktur **Monorepo** (`mobile/` & `backend/`).
- **Navigasi Utama Etalase:** 4 tab navigasi bawah (`Beranda`, `Favorit`, `Pesanan`, `Akun`) dengan ikon **Keranjang** (ber-badge angka) dan **Notifikasi** di *App Bar* atas; alur transaksi ringkas (*Splash* otomatis, *Checkout* 1 layar, *Pesanan Saya* 1 layar bertab).
- **Arah Rasa Visual:** **Clean Botanical Modern — *Strict Zero AI-Slop*** (80% minimalis bersih-tegas setia pada logo & Design System UTS + 20% sentuhan *surface* lembut dan aksen hijau botani yang fungsional, tanpa dekorasi/badge tak penting). Detail token warna, tipografi, dan grid didelegasikan ke `.agents/rules/DESIGN.md`.

---

## Integrations and Operations

| Integrasi Eksternal | Peran di Sistem | Batas Operasional |
| :--- | :--- | :--- |
| **Midtrans Sandbox** | Pembuatan Snap Token, tampilan pembayaran digital (VA/QRIS/e-Wallet), & *Webhook* status otomatis. | Mode Sandbox (gratis, tanpa transaksi uang rupiah asli); seluruh *Server Key* & verifikasi *Webhook* wajib hidup di Backend CI4. |
| **RajaOngkir Komerce (API V2)** | Data wilayah resmi bertingkat (Provinsi → Kota → Kecamatan) dan kalkulasi tarif + estimasi kurir *real-time*. | *Free Tier* (~100 hit/hari); *API Key* disimpan eksklusif di Backend CI4; daftar wilayah **wajib di-*cache* di MySQL CI4** agar kuota harian terfokus untuk cek ongkir Checkout; *origin* diatur `Owner`. |
| **Firebase Cloud Messaging (FCM)** | Pengiriman notifikasi *push* ke HP saat status pembayaran/pesanan/pembatalan berubah. | Registrasi *device token* tersimpan di MySQL dan dipicu dari Backend CI4. |
| **WhatsApp Toko (Deep Link)** | Kanal tindak lanjut bantuan dan keluhan pasca-terima dari Halaman Bantuan / FAQ. | Tautan eksternal tanpa penyimpanan tiket keluhan di database lokal. |

*(Detail struktur folder, pola layer Backend/Mobile, dan keamanan teknis didelegasikan ke `.agents/rules/ARCHITECTURE.md`).*

---

## Decisions

| ID | Keputusan yang Dipilih | Alasan Utama | Alternatif yang Dikalahkan |
| :--- | :--- | :--- | :--- |
| `DEC-1` | Single-Store Tunas Mekar Jaya dengan UX ala Marketplace | Fokus bisnis selaras kios lokal UTS tanpa kompleksitas split ongkir & escrow | Multi-Vendor Marketplace |
| `DEC-2` | Integrasi Midtrans Snap asli mode **Sandbox** | Gratis tanpa dokumen usaha, alur API & *Webhook* 99% identik Production | Simulasi bayar *dummy* lokal / Live Production berbiaya MDR |
| `DEC-3` | **Menghapus COD** *(Revisi Sadar Wireframe 14 UTS)* | Tanaman hidup berisiko mati jika paket COD ekspedisi ditolak saat retur | Mempertahankan opsi COD dari wireframe UTS |
| `DEC-4` | Pembelian tunai *walk-in* outlet berada di luar sistem | Mencegah *scope creep* membangun modul kasir POS terpisah | Menambahkan modul POS kasir gerai di dalam aplikasi |
| `DEC-5` | Integrasi **API Cek Ongkir** asli (RajaOngkir/Komerce) | Tarif kurir realistis sesuai pihak ketiga & menjadi target eksplorasi teknis tim | Master tabel tarif ongkir flat buatan toko sendiri |
| `DEC-6` | **Mode Admin Adaptif di Flutter** (CI4 100% REST API murni) | Fokus tim kuliah pada 1 UI Flutter & mempermudah foto tanaman langsung dari kamera HP | Web Admin terpisah menggunakan CI4 HTML Views |
| `DEC-7` | Struktur **Monorepo** (`mobile/` + `backend/`) | Memudahkan sinkronisasi kontrak API `openapi.json` & koordinasi tim 3 orang | Multi-repo terpisah untuk Flutter dan CodeIgniter 4 |
| `DEC-8` | **Checkout 1 Layar Terpadu + *Bottom Sheet*** *(Revisi Sadar Wireframe 10–13 UTS)* | Memangkas 4 klik bertahap menjadi 1 layar cepat ala Shopee/Tokopedia | Checkout *wizard* 4 layar terpisah persis UTS |
| `DEC-9` | **Splash Otomatis + Akses `Guest`** *(Revisi Sadar Wireframe 1–2 UTS)* | Pengunjung bisa langsung melihat katalog tanpa hambatan tombol "Mulai" atau paksa login awal | Splash dengan tombol "Mulai" & wajib login sebelum Beranda |
| `DEC-10` | **Bottom Nav 4 Tab** (`Beranda \| Favorit \| Pesanan \| Akun`) + App Bar Keranjang/Notif *(Revisi Sadar UTS)* | Menghilangkan tab `Katalog` yang tumpang tindih dengan `Beranda` & memudahkan akses Keranjang | 5 tab bawah persis UTS (`Beranda, Katalog, Favorit, Pesanan, Akun`) |
| `DEC-11` | **Penyatuan Katalog & Pencarian + Bar Urutkan** *(Revisi Sadar Wireframe 5–7 UTS)* | Menghindari 2 layar daftar produk duplikat sekaligus melengkapi fitur sortir standar marketplace | Halaman Katalog dan Hasil Pencarian terpisah tanpa fitur sortir |
| `DEC-12` | **Menghapus Layar Pilih Metode Pembayaran Terpisah di Flutter** *(Revisi Sadar Wireframe 14 UTS)* | Mencegah pembeli memilih metode bayar 2 kali karena Midtrans Snap sudah menyediakannya | Membuat layar pilih metode manual di Flutter sebelum membuka Snap |
| `DEC-13` | **Penyatuan `Pesanan Aktif` & `Riwayat Selesai` menjadi 1 Layar Bertab Status** *(Revisi Sadar Wireframe 18–19 UTS)* | Akses seluruh status pesanan (termasuk Batal/Refund) lebih cepat dalam sekali geser ala marketplace | Dua halaman terpisah untuk Pesanan Aktif dan Riwayat Selesai |
| `DEC-14` | Menambahkan ***Checkbox* Parsial Keranjang** & tombol **`Beli Sekarang`** di Detail Produk | Menyamakan fleksibilitas pembelian dengan standar marketplace populer | Checkout wajib seluruh isi keranjang sekaligus |
| `DEC-15` | Refund via Dashboard PG / Admin dengan status terlacak (`Menunggu Refund → Refund Selesai`) | Transparan bagi pembeli tanpa harus membangun sistem dompet/ledger saldo internal | Sistem Saldo/Dompet internal aplikasi |
| `DEC-16` | Menu Bantuan via **Info FAQ + Tautan WhatsApp Toko** | Sederhana, realistis untuk operasional kios lokal, dan tidak membebani database tiket | Form pengiriman tiket keluhan tersimpan di database lokal |
| `DEC-17` | Menyertakan FCM, Ulasan+Foto, & Voucher di Epik 3 sambil menunda Dark Mode & Multi-Bahasa | Waktu pengerjaan hingga UAS Januari cukup untuk eksplorasi teknis pilihan sambil menjaga fokus *Light Mode* | Memangkas fitur eksplorasi atau memaksakan Dark Mode sekaligus |
| `DEC-18` | Durasi *countdown* pembayaran **seragam 1 jam** di Midtrans Snap & *Auto-Cancel* | Mencegah stok tanaman hidup langka terkunci seharian & realistis diuji saat demo | 24 jam seragam / durasi dinamis beda per kanal |
| `DEC-19` | Biaya Kemasan Protektif dihitung **per item tanaman hidup** (`butuh_kemasan_protektif`) | Adil bagi pembeli (pupuk/pot biasa Rp0) dan merefleksikan kebutuhan packing tanaman hidup | *Flat* per pesanan / bertingkat ukuran pot |
| `DEC-20` | Voucher Diskon bersifat ***non-stackable*** (maks. 1 kode per Checkout) | Menjaga rumus diskon & sinkronisasi nominal Midtrans tetap bersih dan bebas *abuse* | *Stackable* multi-voucher dalam 1 transaksi |
| `DEC-21` | Batas foto ulasan **maks. 3 foto, maks. 2 MB/foto** + kompresi Flutter | Cukup untuk 3 sudut bukti tanaman segar, hemat *storage* CI4, dan cepat dimuat | 5 foto (5 MB/foto) / 1 foto tunggal |
| `DEC-22` | Menggunakan **RajaOngkir Komerce API V2** (*Free Tier* ~100 hit/hari, tingkat Kecamatan + *cache* MySQL CI4) | Gratis tanpa saldo prabayar, mendukung 3 dropdown wilayah klasik Indonesia + *Direct Search*, dan aman kuota berkat *caching* | Biteship API (*pay-per-request* di *live* & fokus *area_id*/koordinat) |

---

## Open Questions

*Seluruh pertanyaan terbuka (`OQ-1` s.d. `OQ-5`) telah disepakati tuntas pada 2026-11-28 dan dipindahkan menjadi aturan resmi di seksi `Rules` & `Decisions`. Tidak ada `[NEEDS CLARIFICATION]` yang tersisa.*

---

## Business Decision & Revision Log (BDR)
<!-- PRD_REVISION_LOG_START -->
- **[2026-11-28] [BDR-001 — Baseline PRD]:** Pengesahan spesifikasi produk awal hasil `/forge-constitution` Tahap 1–2 (cetak susulan sinkronisasi FORGE v2.1.0, mencakup seluruh 17 keputusan kunci, 15 aturan bisnis, 5 user journey, 28 kebutuhan fungsional, dan revisi sadar atas `LaporanUTS_Kelompok5_Revisi.docx`).
- **[2026-11-28] [BDR-002 — Penutupan OQ-1 s.d. OQ-5]:** Penguncian durasi *countdown* bayar seragam 1 jam (`DEC-18`), rumus Biaya Kemasan Protektif per item tanaman hidup (`DEC-19`), voucher *non-stackable* (`DEC-20`), batas foto ulasan maks. 3 foto / 2 MB + kompresi Flutter (`DEC-21`), serta RajaOngkir Komerce API V2 tingkat Kecamatan + *caching* wilayah MySQL CI4 (`DEC-22`). Status `Open Questions`: 0 tersisa.
<!-- PRD_REVISION_LOG_END -->
