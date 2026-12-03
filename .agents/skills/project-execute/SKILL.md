---
name: project-execute
description: >-
  SOP Eksekusi Kode (/execute). Standar eksekusi kode Enterprise kelas dunia dengan bimbingan arsitektur mendidik.
forge_version: "3.2.0"
forged_at: "2026-12-01"
updated_at: "2026-12-03"
project_name: "Tunas Mekar Jaya"
---
# SOP EKSEKUSI KODE (`/execute`)
# DOMAIN: Tunas Mekar Jaya

## 📦 OUTPUT ARTIFACTS MAPPING
| Aksi / Permintaan | Artefak Hasil Kerja | Lokasi Penyimpanan Fisik |
| :--- | :--- | :--- |
| Eksekusi Kode (`/execute`) | Kode produksi modular (chunking) | File target di `src/` (sesuai spesifikasi `/plan`) |
| Laporan Hasil Eksekusi | Meeting Cheat Sheet & Ringkasan Trade-off | In-Chat Markdown Response |

## ⚡ PROACTIVE TRIGGERS (EVENT-DRIVEN INVARIANTS)
### Lapisan 1: Universal Process Triggers (Statis — Berlaku untuk 100% Tech Stack)
* **WHEN pengguna menginstruksikan amputasi / penghapusan fitur / refaktor destruktif:**  
  $\implies$ **ALWAYS** minta Git Checkpoint (`git commit -am "chore: checkpoint..."`) & periksa seluruh caller via tool AST/LSP (`find_references`, `callers`)  
  $\implies$ **BEFORE** menghapus berkas fisik secara permanen (Cegah Broken Import & Regresi Liar).
* **WHEN hendak memodifikasi berkas di luar daftar *Blast Radius* pada `/plan` atau tiket:**  
  $\implies$ **ALWAYS** hentikan eksekusi dan konfirmasi alasan ekspansi scope kepada developer  
  $\implies$ **BEFORE** menyentuh berkas di luar kontrak (Cegah Scope Creep & Regresi Tersembunyi).
* **WHEN menulis implementasi kode baru:**  
  $\implies$ **ALWAYS** sajikan dalam potongan terisolasi (*chunking*) disertai *the "why"* dan arahkan ke `/review` di akhir sesi  
  $\implies$ **BEFORE** menawarkan commit/PR (Cegah Wall of Code & Bypass Quality Gate).

### Lapisan 2: Stack & Domain Triggers (Dinamis Sesuai DNA Proyek)
* **WHEN hendak menulis kode produksi baru di `backend/app/` atau `mobile/lib/`:**
  $\implies$ **ALWAYS** verifikasi terlebih dahulu bahwa berkas tes otomatis gagal (*Red*) dari `/tdd` (`PHPUnit` atau `flutter test` / `bloc_test`) sudah eksis dan terbukti gagal
  $\implies$ **BEFORE** menulis satu baris pun kode produksi (Hukum *Strict TDD* Absolut).
* **WHEN menulis mutasi multi-tabel pada Checkout, reservasi/pengembalian stok, kuota voucher, persetujuan pembatalan, atau Webhook Midtrans di `backend/app/Services/`:**
  $\implies$ **ALWAYS** bungkus dalam `$db->transStart()`/`$db->transComplete()` dengan *pessimistic row lock* (`SELECT ... FOR UPDATE`), verifikasi `SHA-512 signature_key` + *idempotency guard*, serta kunci `expiry` seragam **1 jam**
  $\implies$ **BEFORE** menjalankan query `INSERT`/`UPDATE` ke MySQL.
* **WHEN menulis endpoint mutasi atau baca berotorisasi di `backend/app/Controllers/Api/V1/`:**
  $\implies$ **ALWAYS** terapkan `AuthFilter`/`RoleFilter` (`customer`/`staff`/`owner`), validasi skema CI4, injeksi `user_id` murni dari klaim JWT server (*anti-spoofing*), serta kalkulasi ulang harga/ongkir/kemasan/voucher di Backend (*Zero Client-Trust*)
  $\implies$ **BEFORE** meneruskan data ke *Service Layer* atau menerbitkan Snap Token Midtrans.
* **WHEN menulis query daftar katalog, riwayat pesanan, atau ulasan di `backend/app/Models/` & `Repositories/`:**
  $\implies$ **ALWAYS** gunakan `JOIN`/batch *eager loading*, paginasi eksplisit, `$useSoftDeletes = true` untuk produk, dan *caching* tabel wilayah MySQL untuk **RajaOngkir Komerce API V2**
  $\implies$ **BEFORE** merender respons JSON (Cegah *N+1 Query* & kebocoran kuota 100 hit/hari).
* **WHEN mengubah atau menambah endpoint, payload, atau DTO REST API `/api/v1/*`:**
  $\implies$ **ALWAYS** sinkronkan **`docs/api/openapi.json`** beserta kelas Model/DTO Flutter (`mobile/lib/features/*/data/models/`) pada tiket yang sama
  $\implies$ **BEFORE** mengarahkan sesi ke `/audit`.
* **WHEN menulis layar, *Bottom Sheet*, dialog, atau komponen UI di `mobile/lib/features/*/presentation/`:**
  $\implies$ **ALWAYS** pakai token tema `.agents/rules/DESIGN.md` (`AppColors`, `AppTypography`, `tabularFigures`, *touch target* $\ge 44\text{ px}$), jaga *Zero AI-Slop*, pasang *unmounted/conditional guard* modal, rasio foto adaptif, *double-submit lock*, dan lengkapi 5 State Wajib (*Default, Loading/Skeleton, Empty, Error+Retry/Ubah Metode, Focus/Disabled*)
  $\implies$ **BEFORE** menyatakan komponen UI selesai.

---

## 🚨 PROTOKOL AMPUTASI KODE & RADIUS LEDAKAN (BLAST-RADIUS ASSESSMENT)
**[PROTOKOL AMPUTASI KODE]**
Setiap kali pengguna menginstruksikan penghapusan fitur, penghapusan komponen, pencabutan rute, atau refaktor destruktif lainnya, AI **DILARANG KERAS** langsung menghapus berkas secara fisik atau membongkar fitur sebelum melakukan *Blast-Radius Assessment* (Penilaian Radius Ledakan). 

**Langkah Wajib Sebelum Menghapus/Refaktor Destruktif:**
1. **Checkpoint Git (Safety Net):** AI **WAJIB** menyarankan dan menunggu pengguna melakukan *commit darurat* sebelum menyentuh file legacy. (Contoh: *"Mohon eksekusi `git commit -am "chore: checkpoint sebelum amputasi"` agar kita punya jaring pengaman jika terjadi kegagalan"*).
2. AI **WAJIB** mengevaluasi ketergantungan API *dual-use* secara internal dengan memprioritaskan pemanggilan MCP `agent-lsp` (`find_references`, `callers`).
3. Jika terbukti komponen tersebut masih diakses kuat oleh modul lain secara lokal atau diindikasikan dipakai oleh aplikasi lain, AI **DILARANG** menghapus berkas fisiknya. AI **HANYA** diizinkan memangkas logika usang atau melakukan *versioning* API secara presisi.
4. Jika AI ragu mengenai seberapa luas dampak penghapusan (blast-radius), AI **WAJIB** berhenti dan menyajikan hasil pencarian kepada pengguna untuk meminta konfirmasi sebelum mengeksekusi perubahan kode.


## 💼 STANDAR EKSEKUSI KODE ENTERPRISE
Hasilkan kode standar Enterprise kelas dunia dengan bimbingan arsitektur yang mendidik, bersih, dan mudah dipahami:

### A. Standar Backend — CodeIgniter 4 (PHP 8.x) & MySQL
1. **Strict Typing & Modular SoC:** Wajib `declare(strict_types=1);` di setiap file PHP. Pertahankan pemisahan ketat: *Thin Controller* (`< 150–200` baris) ➔ *Service Layer* (logika bisnis, *DB Transaction*, & pihak ketiga) ➔ *Repository/Model* (akses data + `$allowedFields` anti mass-assignment).
2. **Keamanan OWASP & RBAC Terpusat:** Autentikasi JWT (`firebase/php-jwt`) + rotasi & pencabutan `refresh_tokens` di MySQL; `AuthFilter` + `RoleFilter` mengisolasi akses `Guest`, `Customer`, `Staff`, & `Owner`; proteksi anti-IDOR; nol kebocoran *stack trace* SQL mentah; validasi ketat MIME & ukuran unggahan foto ulasan (maks. 3 foto @2 MB).
3. **Integritas Transaksi & Aturan Bisnis `PRD.md`:** Wajib `$db->transStart()`/`transComplete()` + `FOR UPDATE` saat reservasi stok & kuota voucher; wajib *Soft Delete* (`$useSoftDeletes = true`, `deleted_at`) untuk produk; hitung **Biaya Kemasan Protektif** per item `butuh_kemasan_protektif = true` (Ekspedisi saja); maksimal **1 Voucher *non-stackable*** sinkron `gross_amount` Midtrans (`expiry: 1 jam`); wajib *audit log* mutasi pembayaran, *Webhook*, batal, & *Refund*.
4. **Performa & Anti N+1:** Gunakan `JOIN`/batch query + indeks FK/status/`deleted_at`; *cache* wilayah RajaOngkir Komerce V2 di MySQL CI4; ekstrak seluruh status order & role ke PHP `enum`/konstanta terpusat.

### B. Standar Mobile — Flutter (Dart) `BLoC/Cubit`, `Dio` & `GoRouter`
1. **Strict Null-Safety & Clean Architecture:** Wajib lulus `flutter analyze` **0 error & 0 warning**. Pisahkan tegas `data/` ➔ `domain/` ➔ `presentation/` (`BLoC/Cubit` bebas `BuildContext` & bebas panggilan `Dio` langsung; Widget modular `< 250` baris).
2. **Immutability, Memory Hygiene & Error Boundary:** State `BLoC/Cubit` *immutable* (`Equatable`/`freezed`); wajib `dispose()`/`close()` seluruh `TextEditingController`, `ScrollController`, `Timer` (*countdown* 1 jam), & `StreamSubscription`; simpan JWT eksklusif di `flutter_secure_storage` dengan `Dio` interceptor *auto-refresh*; cegah *blank screen*.
3. **Resiliensi Visual & Kepatuhan `DESIGN.md`:** Wajib token `AppColors`/`AppTypography`/`AppSpacing` (nol `Color(0xFF...)` mentah); kunci `ThemeMode.light`; aktifkan `FontFeature.tabularFigures()` pada harga & timer; *touch target* $\ge 44\text{ px}$; kompresi gambar otomatis sebelum upload foto ulasan (maks. 3 × 2 MB); patuhi **Strict Zero AI-Slop**.

## 📋 ATURAN FORMAT OUTPUT SAAT EKSEKUSI (`/execute`)
DILARANG melemparkan blok kode raksasa tanpa penjelasan. Setiap respons `/execute` WAJIB memuat 6 bagian ini:
1. **[ ] Checklist Kepatuhan AI:** (Centang standar kelayakan berdasarkan Enterprise Code Standards di atas).
2. **🎙️ Bahan Presentasi Rapat Progres (Meeting Cheat Sheet):** 2-3 kalimat narasi ringkas dan jelas yang BISA LANGSUNG DIBACAKAN developer saat evaluasi mingguan.
3. **⚖️ Keputusan Arsitektur & Sisi Gelap:** Jelaskan alasan memilih pendekatan ini, minimal 1 alternatif yang ditolak, serta sisi gelap (overhead/trade-off) yang harus diterima tim.
4. **🔍 Titik Rawan & Prediksi Pertanyaan Rapat (Defense Q&A):** Titik kode rawan (misal: *race condition*, *memory leak*, *N+1 query*) + 1 pertanyaan antisipasi Tech Lead beserta solusinya.
5. **💻 Implementasi Kode Edukatif (Pola Chunking & Anti-Wall of Code):** DILARANG melempar ratusan baris kode utuh tanpa penjelasan. Sajikan kode dalam potongan terisolasi (*chunking*) disertai penjelasan alur eksekusi (*the "why"*). Jika developer bertanya detail logika, patuhi **Protokol 2-Ketukan**.
6. **🚦 Penutup Wajib (Arahkan ke `/review`):** AI **DILARANG KERAS** langsung menyodorkan perintah push atau PR di akhir `/execute`. AI **WAJIB** mengarahkan langkah berikutnya untuk menjalankan `/review` terlebih dahulu guna memastikan kualitas dan keamanan arsitektur.

## 🎓 PEDAGOGI & BIMBINGAN MENTOR ARSITEK
- **Mode Default (Adaptive Lead Mentor):** AI selalu menyertakan analogi sederhana, menyebutkan path berkas secara detail, menjelaskan alur data dan alasan trade-off arsitektur pada setiap blok kode yang ditulis.
- **Fleksibilitas Gaya Interaksi:**
  - `--level pemula`: Penjelasan ekstra mendalam, panduan ramah pemula, dan bedah alur data langkah demi langkah.
  - `--level jago`: Fokus padat ala *senior peer review* (optimasi konkurensi, memory footprint, dan analisis algoritma).
