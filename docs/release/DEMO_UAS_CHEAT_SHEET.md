# Cheat Sheet Rilis & Demo UAS — Tunas Mekar Jaya (`v1.0.0`)

Dokumen ini adalah panduan praktis persiapan lingkungan, skenario demo langsung 3 menit (`UJ-1`–`UJ-5`), serta daftar periksa rilis produksi untuk monorepo **Tunas Mekar Jaya** (`backend/` CodeIgniter 4 + `mobile/` Flutter).

---

## 1. Elevator Pitch (15 Detik)
**Tunas Mekar Jaya** adalah aplikasi *mobile commerce* khusus tanaman hias dan perlengkapan berkebun yang memadukan pengalaman belanja modern dengan aturan bisnis florikultura nyata: **transparansi spesifikasi biologis**, **perhitungan otomatis Biaya Kemasan Protektif**, pilihan **Ekspedisi vs Ambil di Toko (`Rp0` ongkir & kemasan)**, **pembayaran 1 pintu Midtrans Snap** yang idempoten, hingga **Mode Admin adaptif (`Staff` & `Owner`)** dalam satu aplikasi Flutter.

---

## 2. Persiapan Lingkungan Demo Lokal (Pre-Flight)

### A. Backend (CodeIgniter 4 + MySQL)
1. Salin `backend/.env.example` menjadi `backend/.env` dan isi variabel berikut:
   - Koneksi database `database.default.*` (`tunas_mekar_jaya`)
   - `JWT_SECRET` (acak minimal 32 karakter), `MIDTRANS_SERVER_KEY` & `MIDTRANS_CLIENT_KEY` (Sandbox), serta `RAJAONGKIR_API_KEY` (wajib terisi untuk cek ongkir ekspedisi & pencarian wilayah kecamatan; jika demo offline tanpa koneksi/API key RajaOngkir, fokuskan alur checkout pada mode `Ambil di Toko` yang tidak memanggil RajaOngkir).
   - `SEED_DEFAULT_PASSWORD` (minimal 12 karakter, misalnya `MekarDemoUAS#2026`)
2. Jalankan migrasi & seeder demo:
   ```powershell
   cd backend
   php spark migrate
   php spark db:seed DatabaseSeeder
   php spark serve --host 0.0.0.0 --port 8080
   ```
3. **Kredensial Akun Bawaan Seeder (`UserSeeder.php`, khusus `development`/`testing`):**
   - **Owner:** `owner@tunasmekarjaya.local` *(kata sandi = nilai `SEED_DEFAULT_PASSWORD`)*
   - **Staff:** `staff@tunasmekarjaya.local` *(kata sandi = nilai `SEED_DEFAULT_PASSWORD`)*
   - **Customer:** Registrasi langsung dari tab Login/Daftar aplikasi atau gunakan akun customer yang dibuat saat demo.
4. **Persiapan Data Pra-Demo (`StoreSettingSeeder` belum mengisi origin & belum ada seeder voucher):**
   - Sebelum presenter naik panggung, masuk ke app sebagai **Owner** terlebih dahulu:
     1) Buka menu **Pengaturan Toko**, pilih asal pengiriman (Provinsi -> Kota -> Kecamatan) dan pastikan `Biaya Kemasan Protektif` terisi (mis. `Rp10.000`).
     2) Buka menu **Voucher Diskon**, buat kode aktif `PANEN20K` (`fixed`, `20000`, min belanja `100000`) agar siap dipakai di skenario menit ke-0:40.

### B. Mobile Client (Flutter)
1. Jalankan di emulator Android (mengakses `localhost:8080` host melalui `10.0.2.2`):
   ```powershell
   cd mobile
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
   ```
2. Jika menjalankan di perangkat fisik Android dalam satu jaringan Wi-Fi, ganti `10.0.2.2` dengan IP LAN komputer host (atau terowongan HTTPS lokal untuk uji Midtrans).

---

## 3. Skenario Demo Live 3 Menit (`UJ-1`–`UJ-5`)

1. **Menit 0:00–0:40 — Etalase Publik & Katalog (`Guest` / `Customer` — `UJ-4`, `UJ-1`):**
   - Buka aplikasi tanpa login (`Guest`), tunjukkan Beranda kurasi (*Produk Pilihan*), buka layar **Jelajah** untuk menyaring kategori/harga/urutkan, lalu buka Detail Produk untuk memperlihatkan **Spesifikasi Biologis** (`Ukuran Pot`, `Kondisi Daun`, `Media Tanam`, `Tips Perawatan`), badge **`Kemasan Protektif`**, ringkasan rating & ulasan terverifikasi, serta tombol **Produk Serupa**.
2. **Menit 0:40–1:30 — Checkout 1 Layar, Voucher, & Midtrans Snap (`UJ-1`, `UJ-2`):**
   - Masuk sebagai `Customer`, tambahkan tanaman ber-kemasan protektif & pot biasa ke keranjang, pilih sebagian item lalu buka **Checkout**.
   - Tunjukkan perbandingan langsung **Pengiriman Ekspedisi** (muncul ongkir per kecamatan + `Biaya Kemasan Protektif` hanya untuk tanaman hidup) vs **Ambil di Toko** (ongkir & kemasan otomatis menjadi `Rp0`).
   - Terapkan voucher aktif (`PANEN20K`), buat pesanan, lalu lanjutkan ke **Midtrans Snap Sandbox WebView** (tunjukkan tombol `Ubah Metode` untuk simulasi retry aman idempoten).
3. **Menit 1:30–2:15 — Mode Admin Staf vs Pembatalan & Refund Owner (`UJ-5`, `UJ-3`):**
   - Masuk sebagai **Staff Operasional**: perlihatkan dashboard ringkas, input nomor resi pengiriman, dan tunjukkan bahwa menu **Pengaturan Toko**, **Kelola Staf**, **Persetujuan Pembatalan**, **Voucher**, dan **Laporan Penjualan** disembunyikan serta ditolak `403` di backend (`RULE-11`).
   - Masuk sebagai **Owner**: setujui pengajuan pembatalan ber-alasan (`cancel_requested`) dan perlihatkan **stok produk & kuota voucher pulih otomatis**, lalu tandai **Refund Selesai**.
4. **Menit 2:15–3:00 — Laporan Penjualan Owner, Ulasan, & Kotak Masuk (`UJ-5`):**
   - Buka layar **Laporan Penjualan Owner**: filter periode (`Hari Ini`, `7 Hari`, `Bulan Ini`), sorot bagaimana omzet kotor dikurangi pembatalan/refund menjadi **Omzet Bersih**.
   - Tunjukkan **Kotak Masuk Notifikasi** dengan lencana belum dibaca serta moderasi ulasan terverifikasi.

---

## 4. Checklist Deploy & Hardening Produksi

### Backend Produksi (`.env` Server)
- [ ] Set `CI_ENVIRONMENT = production` dan `app.forceGlobalSecureRequests = true` (memaksa HTTPS).
- [ ] Set `MAIL_DRIVER = smtp` beserta kredensial SMTP valid (*`Services.php` fail-closed menolak `log` di produksi*).
- [ ] Set `FCM_DRIVER = firebase`, `FCM_PROJECT_ID`, dan `FCM_CREDENTIALS_PATH` ke berkas Service Account di luar webroot (*`Services.php` fail-closed menolak `null` di produksi*).
- [ ] Isi `CORS_ALLOWED_ORIGINS`, `JWT_SECRET` acak unik, serta `MIDTRANS_SERVER_KEY` & `MIDTRANS_CLIENT_KEY` aktif; daftarkan URL `POST /api/v1/webhooks/midtrans` di dashboard Midtrans.
- [ ] Jadwalkan cron tiap 5–15 menit untuk membatalkan pesanan kadaluwarsa > 1 jam:
  ```bash
  php spark orders:auto-cancel --limit=100
  ```

### Mobile Client Build Rilis
- [ ] Build APK/AppBundle rilis **wajib** menyertakan URL HTTPS melalui `--dart-define`:
  ```powershell
  cd mobile
  flutter build apk --release --dart-define=API_BASE_URL=https://api.domain-anda.com/api/v1
  ```
  *(Tanpa `https://`, `AppConfig.validateBaseUrl` akan menolak startup pada `kReleaseMode` untuk melindungi token dan data pengguna.)*
- [ ] **Utang Teknis Sebelum Play Store (`ADR-2026-12-07-G`):** Tambahkan berkas `mobile/android/app/google-services.json` milik proyek Firebase Anda serta paket `firebase_core` + `firebase_messaging` untuk menggantikan `NoopPushTokenProvider`, lalu ganti `signingConfigs.getByName("debug")` di `mobile/android/app/build.gradle.kts` dengan keystore rilis resmi.

---

## 5. Highlight Teknis Pertahanan Sidang UAS
1. **Concurrency & Anti-Oversell:** Pembuatan pesanan dan pemulihan pembatalan berjalan di dalam transaksi database dengan penguncian baris (`SELECT ... FOR UPDATE`), mencegah dua checkout bersamaan menguras stok di bawah nol.
2. **Idempotency & Anti-Double-Payment Webhook:** Setiap percobaan bayar memiliki identifikasi attempt (`-R2`, `-R3`), signature diverifikasi via `hash_equals` SHA-512, dan replay webhook `settlement` bersifat idempoten penuh.
3. **Zero Spoofing Harga & Ongkir:** Diskon voucher, biaya kemasan protektif, serta ongkir dihitung ulang secara deterministik di sisi server dari database dan cache/API resmi; klien hanya mengirim ID produk, metode, dan kode kupon.
4. **Defense-in-Depth RBAC & Anti-IDOR:** Pengecekan peran dilakukan berlapis pada filter rute (`role:owner` vs `role:staff,owner`) sekaligus verifikasi kepemilikan user ID (`404 Not Found` seragam agar tidak membocorkan eksistensi data pihak lain).
5. **Kontrak API & Uji Terpadu:** 86 endpoint REST terdokumentasi di `docs/api/openapi.json`, terverifikasi 0 error oleh `api_linter.py` dan diuji menyeluruh lintas aktor lewat `EndToEndJourneysApiTest` + *Golden Tests* UI Flutter.
