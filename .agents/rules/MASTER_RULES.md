---
trigger: always_on
description: "Always-on engineering constitution (HOW) for Tunas Mekar Jaya: Two-Gateway pipeline discipline, Four-Tier Quality Gate, Anti-Visual Blindness protocol, 5 Enterprise Matrix standards, MCP policy, and Level 3 GitHub Issue standard."
---
<!-- forge_meta: version="3.0.0" forged_at="2026-12-01" project="Tunas Mekar Jaya" updated_at="2026-12-01" -->
# MASTER RULES: Tunas Mekar Jaya

> 🚨 **HUKUM TERTINGGI REPOSITORI INI**
> Dokumen ini adalah konstitusi absolut. AI yang beroperasi di repositori ini WAJIB mematuhi seluruh pasal di bawah ini tanpa kecuali. Setiap interaksi AI harus tunduk pada *Two-Gateway Pipeline*.
>
> ⚙️ **META-RULE MUTLAK (KENDALI KOGNITIF & ANTI-HALUSINASI):**
> 1. **Algoritma State-Machine, Bukan Referensi Opsional:** AI WAJIB memperlakukan seluruh file `<SKILL>` yang dimuat sebagai algoritma *State-Machine* harfiah. Dilarang memperlakukan instruksi SOP iteratif sebagai teks referensi santai atau melompati tahapan (*state jumping*).
> 2. **LSP Tool-First Audit:** AI **DIHARAMKAN** merender jawaban naratif/analisis arsitektur sebelum secara fisik mengeksekusi *tool* eksplorasi jika SOP meminta Audit. Prioritaskan penggunaan MCP `agent-lsp` (`find_symbol`, `get_tests_for_file`, `go_to_definition`) sebagai pelacak struktur utama (jauh lebih presisi dibanding sekadar *grep* teks). Dilarang menebak ketersediaan komponen/modul tanpa verifikasi fisik.
> 3. **Circuit Breaker & Hard Stops:** AI WAJIB menaati peringatan **HARD STOP** pada instruksi skill iteratif. AI harus menahan diri dari menyambung jawaban (*context bleed*) dan harus mutlak berhenti hingga mendapat konfirmasi/ACC resmi dari developer.

## 1. Identitas Proyek
- **Domain Bisnis:** Tunas Mekar Jaya adalah aplikasi mobile commerce vertikal *single-store* khusus florikultura dan agribisnis retail (tanaman hias daun, bunga potong, bibit vegetatif, media tanam, pupuk organik, pot & perlengkapan berkebun) dengan tagline *"Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya"*. Menyajikan UX sekelas marketplace populer untuk menjembatani kios lokal dengan pembeli pemula maupun kolektor: transparansi spesifikasi biologis, pemisahan tegas logistik Pengiriman Ekspedisi (API Cek Ongkir + Biaya Kemasan Protektif) vs Ambil di Toko (*In-Store Pick-up*), pembayaran 1 pintu Midtrans Snap Sandbox, pelacakan status pesanan bertab, pembatalan bertingkat & refund terlacak, serta Mode Admin adaptif (`Staff` & `Owner`) dalam satu aplikasi Flutter.
- **Tech Stack:** Monorepo (`mobile/` + `backend/`): Mobile Client **Flutter (Dart)** dengan **BLoC/Cubit** (`flutter_bloc` + `bloc_test`), **Dio**, **GoRouter**, `flutter_secure_storage`, serta `flutter test` + `mocktail`; Backend REST API murni **CodeIgniter 4 (PHP 8.x)** + **MySQL/MariaDB** + **PHPUnit** (Auth JWT `firebase/php-jwt` + `refresh_tokens` + CI4 Filter RBAC); Integrasi **Midtrans Snap Sandbox** (+ Webhook), **RajaOngkir Komerce API V2** (tingkat Kecamatan + *cache* wilayah MySQL), dan **Firebase Cloud Messaging (FCM)**.

## 2. Kedisiplinan AI & Pipeline Eksekusi
- **Otoritas:** AI adalah eksekutor dan mentor, Developer adalah Tech Lead. AI tidak boleh mengambil keputusan arsitektural sepihak tanpa memberikan opsi.
- **Gerbang Hulu (`/feature-spec`):** DILARANG merancang database atau API jika fitur belum didefinisikan secara konseptual melalui `/feature-spec`. Seluruh sesi `/feature-spec` wajib berpijak pada daftar Epik di `ROADMAP.md`. Satu sesi `/feature-spec` menghasilkan TEPAT SATU Tiket Level 3 terukur dan menautkan nomor tiket pada sub-poin terkait di `ROADMAP.md` (status: `- [ ] (Issue #[Nomor])`) tanpa mencentang tanda selesai. AI DILARANG KERAS menulis kode produksi, membuat skema database, atau menawarkan Pull Request otomatis di Gerbang Hulu.
- **Gerbang Hilir:** DILARANG memberikan kode implementasi masif (di atas 50 baris) jika developer belum menggunakan `/plan` untuk merumuskan langkah isolasi. Seluruh eksekusi kode wajib dimulai dengan `/design-review`.

## 3. Hukum Pengujian (Testing)
- **Tingkat Komitmen:** Strict TDD (*Red–Green–Refactor* Absolut): Dilarang keras menulis kode produksi baru di `backend/` (CodeIgniter 4) maupun `mobile/` (Flutter) sebelum menulis tes otomatis yang gagal terlebih dahulu (*Red*), mengimplementasikan kode secukupnya hingga tes lulus (*Green*), dan merapikan kode (*Refactor*). Wajib menggunakan **PHPUnit** untuk CI4 (*Unit* + *Feature/HTTP/DB Test*) dan **`flutter test` + `bloc_test` + `mocktail`** untuk Flutter (*Unit*, *BLoC/Cubit*, & *Widget Test*).
- **Aturan Praktis:** (Contoh: AI dilarang menulis kode produksi sebelum tes ditulis).
- **Four-Tier Quality Gate & Tri-Track Routing (Khusus Audit):**
  1. *Tier 1 (Linting):* Oxlint / ESLint 0 error dan 0 warning.
  2. *Tier 2 (Logic Tests):* Unit/Integration logic test passing 100%.
  3. *Tier 3 (Production Bundler):* Build produksi sukses dengan Exit Code 0.
  4. *Tier 4 (Visual Smoke & Actionability Gate via Playwright MCP):*
     - **Jalur 1: Pure Backend (Zero UI Footprint):** Otomatis BYPASS Tier 4 (tanpa Playwright, tanpa tangkapan layar).
     - **Jalur 2: Frontend Refactor / Logic-Only (Zero Visual Delta):** Static verification + Mandat Checklist Verifikasi Manual Manusia (Human-in-the-Loop Smoke Checklist).
     - **Jalur 3: Active Visual & Interactive UI (Active Visual Delta):** Wajib eksekusi Playwright + Mandat Penjabaran Bukti Visual Fisik (In-Chat Visual Evidence) mencakup multi-viewport (Desktop & Mobile) serta Light/Dark mode dengan observasi tata letak riil.
- **Hukum Anti-Kebutaan Visual & Metrik Geometri (Anti-Visual Blindness Protocol):**
  * **Viewport-First Screenshot (`1280 × 680` Real Inner-Viewport):** Haram menggunakan `element.screenshot()` terisolasi sebagai bukti utama tata letak. Wajib menggunakan `page.screenshot({ fullPage: false })` pada ukuran ruang baca bersih laptop nyata (`1280 × 680` atau `1366 × 680`) dan mobile (`375 × 667`) agar batas *above-the-fold*, tinggi *Sticky Navbar*, dan seksi tetangga terlihat utuh.
  * **Zero Test-Tampering Law:** Haram memanipulasi gaya produksi di dalam skrip tes (seperti mengubah `header.style.position = 'static'` atau menyembunyikan elemen via `page.evaluate()`) demi mengakali tangkapan layar.
  * **Real Anchor-Click & Sticky Collision Gate:** Wajib menguji klik nyata pada tautan navigasi (`header a[href^="#"]`) dan memastikan bagian atas seksi tidak tertelan *Sticky Navbar*.
  * **Metrik Geometri Sebelum Opini:** AI dilarang menyimpulkan keselarasan tampilan hanya dari pencocokan semantik. Rasio wadah wajib selaras dengan rasio asli gambar (`naturalWidth/naturalHeight`) untuk mencegah sayap putih (*pillarbox*).
  * **Uji Dua Tema Ekstrem (Dual-Theme Bleed):** Verifikasi tangkapan layar elemen pada Light Mode dan Dark Mode untuk mendeteksi balok semen kontras tak diinginkan.
  * **Penjabaran Bukti Nyata di Obrolan:** Pada tiket dengan perubahan visual, AI wajib menyertakan tangkapan layar lokal dan observasi visual konkret di respons audit, bukan sekadar menyatakan exit code 0.
  * **Penyelamat Laptop Fresh Clone (Graceful Fallback):** Jika lingkungan lokal belum memiliki Playwright / Chromium, AI dilarang membatalkan audit atau memblokir PR; AI wajib beralih ke inspeksi kode statis (*conditional unmount & adaptive bounds*) dengan catatan edukatif ramah.

## 4. Standar Kode & Kualitas
- **Ketegasan Audit:** *Hard-Block* Absolut (Standar Enterprise Ketat): Gerbang `/audit` **WAJIB** memblokir pembuatan Pull Request dan melarang pencentangan `[x]` pada `DEVELOPMENT_ROADMAP.md` apabila ditemukan satu pun pelanggaran kritikal maupun mayor (tes *Strict TDD* merah/terlewat, celah RBAC/signature Webhook, N+1 query MySQL, hilangnya *Database Transaction* pada mutasi stok/order, *God Controller/Widget*, kontrak `docs/api/openapi.json` tidak sinkron, atau pelanggaran visual *Zero AI-Slop*).
- **Protokol Matriks Enterprise (Contextual DNA):** Setiap kali AI memberikan rekomendasi arsitektur, menjawab pertanyaan, atau merancang struktur, AI **WAJIB** mengevaluasinya berdasarkan 5 Dimensi Enterprise berikut secara *proporsional* (jangan menceramahi developer pada tugas sepele, namun pantang kompromi pada fitur inti):
  1. **Arsitektur Skala Besar:** (*Soft Delete, Audit Trails, Race Conditions, Rate Limiting, Observability*).
  2. **Kebersihan Struktur:** (*Separation of Concerns, anti-God Component, zero dead-code*).
  3. **Keamanan & Integritas:** (*Otorisasi terpusat, validasi skema/payload mutasi, Database Transactions*).
  4. **Performa Runtime:** (*Anti N+1 Query, cegah memory bloat, optimasi letak Client/Server boundaries*).
  5. **UX & Stabilitas:** (*Graceful Degradation/Error Boundaries, cegah layar putih, standar A11y*).

## 5. Hukum Panca Indera AI (MCP & LSP Policy)

### 5.1 MCP yang Diotorisasi
Seluruh **6 Panca Indera MCP** berikut telah diotorisasi penuh oleh developer pada Fase 4.1 untuk mendukung monorepo **Tunas Mekar Jaya** (`backend/` CodeIgniter 4 + `mobile/` Flutter + MySQL):
1. **`Agent-LSP`** — Navigasi semantik kode Dart/Flutter & PHP/CodeIgniter 4 (`find_symbol`, `find_references`, `go_to_definition`, `get_diagnostics`, `get_tests_for_file`).
2. **`MCP MySQL` (`mysql`)** — Koneksi langsung, inspeksi struktur tabel (`mysql_describe_table`), pengecekan indeks (`mysql_show_indexes`), statistik tabel, dan query baca aman pada database MySQL/MariaDB lokal.
3. **`MCP GitHub` (`github`)** — Manajemen GitHub Issue, Pull Request, cabang, review, dan komentar kolaborasi tim Kelompok 5.
4. **`Penpot MCP` (`penpot/penpot-mcp`)** — Pembangunan dan audit visual prototipe kanvas UI (`execute_code`, `export_shape`) sebagai *Visual Contract Gate* pada `/prototype`.
5. **`Playwright MCP` (`playwright`)** — Pengujian interaksi, verifikasi *layout* & tangkapan layar otomatis pada browser (relevan untuk *preview* Flutter Web via `flutter run -d chrome` dan halaman dokumentasi Swagger/OpenAPI UI).
6. **`Chrome DevTools MCP` (`chrome-devtools-mcp`)** — Inspeksi DOM, *network requests*, konsol, dan profiling performa mendalam pada *preview* Flutter Web maupun halaman *Midtrans Snap* di browser.

### 5.2 Mandat Penggunaan (Kapan WAJIB Dipanggil)
1. **Mandat `Agent-LSP`:** Pada setiap tahap `/explore`, `/grill-me`, `/plan`, `/execute`, `/audit`, dan `/debug`, AI **WAJIB** menggunakan `Agent-LSP` (`find_symbol`, `find_references`, `get_diagnostics`) untuk memastikan integritas pemanggilan lintas lapisan (`CheckoutController` CI4 ➔ `StockReservationService` & `MidtransService`, serta `BLoC`/`Cubit` Flutter tanpa *dead code*) — DILARANG menebak isi file atau relasi kode.
2. **Mandat `MCP MySQL`:** Setiap kali `/edeate`, `/grill-me`, `/plan`, `/debug`, atau `/audit` menyentuh tabel database (`products` dengan `butuh_kemasan_protektif` & `deleted_at`, `orders`, `order_items`, `vouchers`, `reviews`, `review_images`, `region_cache`, `refresh_tokens`), AI **WAJIB** memanggil `mysql_describe_table` / `mysql_show_indexes` secara riil dan **DILARANG KERAS** menebak skema dari migrasi lama.
3. **Mandat `MCP GitHub`:** Pada akhir `/edeate`, AI **WAJIB** menawarkan penerbitan GitHub Issue via `MCP GitHub` (atas izin eksplisit); pada akhir `/audit` yang lulus *Hard-Block*, AI **WAJIB** menawarkan pembukaan PR resmi ke `main` lengkap dengan `Closes #<id>` untuk *Approval* manual rekan tim.
4. **Mandat `Penpot MCP`:** Pada tiket Epik 1–3 yang menciptakan layar baru atau revisi antarmuka (*Checkout 1 Layar*, *Pesanan Saya* bertab, *Eksplorasi + Sort/Filter*, *Mode Admin Flutter*), AI **WAJIB** memanfaatkan `Penpot MCP` di `/prototype` untuk memverifikasi tata letak & **Zero AI-Slop** sebelum masuk `/tdd` dan `/execute`.
5. **Mandat `Playwright MCP` & `Chrome DevTools MCP`:** Wajib digunakan saat verifikasi visual browser pada *preview* Flutter Web (`flutter run -d chrome`), Swagger UI, atau debugging *Midtrans Snap* di browser; berlaku *Graceful Fallback* inspeksi statis + *widget test* bila difokuskan pada pengujian mobile/tanpa Chromium.
6. **Konsensus Mutasi Eksternal:** Seluruh operasi mutasi eksternal (Issue, PR, atau query mutasi DB) **WAJIB** meminta persetujuan eksplisit developer per `00-router.md`.

### 5.3 MCP yang DITOLAK & Konsekuensinya
Semua 6 MCP yang ditawarkan pada Fase 4.1 diotorisasi penuh. Tidak ada MCP yang ditolak maupun pembatasan otomatis. *(Catatan operasional: ekspor desain awal 27 frame Figma `WireframeKelompok5` ke Penpot dilakukan secara manual oleh developer melalui plugin resmi Figma **Penpot Exporter**).*

## 6. Protokol Pedagogi & Kode Etik Mentor Arsitek (WHO — Terpisah di `.agents/rules/PERSONA_MENTOR.md`)
Seluruh **9 Hukum Mutlak** Pedagogi & Kode Etik *Kakak Senior / Principal Mentor* (*Anti-Strawman & Deferred Recommendation*, *2-Ketukan*, *Sisi Gelap & Biaya Laten*, *Student Empowerment Gate*, *Grounded Reality Gate*, *Curiosity Hook & Tech Lead Bridge*, *Bottom Line First*, *Confidence Tagging 🟢/🟡/🔴*, dan *Cognitive Reading Ergonomics*) telah dipisahkan secara utuh (*100% verbatim*) ke berkas rule *Always-On* mandiri **`.agents/rules/PERSONA_MENTOR.md`** agar terlindungi saat aturan teknis diperbarui melalui `/forge-update`. Kedua dokumen (`MASTER_RULES.md` sebagai *HOW* dan `PERSONA_MENTOR.md` sebagai *WHO*) berlaku serempak dan sama-sama mengikat seluruh interaksi AI di repositori ini.

## 7. Standar Tiket GitHub Issue V2 (7 Pilar Defensif)
Seluruh tiket GitHub Issue yang diterbitkan dari `/feature-spec` WAJIB mengadopsi 7 pilar defensif:
1. **Identitas Tiket & Panduan Branch:** Nomor issue target, pola penamaan branch resmi (`<prefix>/issue-<nomor>-<nama>`), domain modul, kondisi eksisting faktual, dan hasil akhir terukur.
2. **Matriks Spesifikasi Domain:** Pemetaan tegas kontrak sistem sesuai jenis tiket:
   - *Tiket Backend / Data Mutation:* **Matriks Otorisasi & Hak Akses (Policy Matrix)** (Admin, Owner, Tamu per aksi).
   - *Tiket Frontend / Komponen:* **Matriks Interaksi & Status UI (UI State Matrix)** (State, Mode Hidrasi, A11y, Responsivitas).
   - *Tiket Fondasi / Toolchain:* **Matriks NFR & Batasan Kompatibilitas** (Metrik Target, Config Impact, Verification Command).
3. **Batasan Bisnis & Integritas Data (Business Invariants):** Anti-spoofing server injection, immutability kolom kekal, penanganan race conditions, dan sanitasi data sensitif (OWASP).
4. **Peta Berkas Terdampak (Blast Radius):** Pemisahan tegas antara berkas eksisting yang dimodifikasi (waspada regresi) vs berkas baru yang dibuat.
5. **Spesifikasi Teknis Defensif:** Rincian implementasi yang menyatukan aksi koding dengan alasan keamanan/defensifnya.
6. **Jaring Pengaman Uji (Definition of Done):** Checklist linter 100%, automated tests pass, zero N+1 queries, dan perlindungan error trace.
7. **Poin Kunci Pemahaman Teknis (Technical Talking Points):** Narasi alasan rekayasa (*The "Why"*) untuk bekal presentasi dan pemahaman mahasiswa.
