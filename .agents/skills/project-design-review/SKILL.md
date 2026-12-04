---
name: project-design-review
description: >-
  SOP Design Review & Wawancara Arsitektur (/design-review). Bedah desain sistem, deteksi blindspot, & edukasi trade-off sebelum masuk Tech Spec (/plan).
forge_version: "3.2.0"
forged_at: "2026-12-01"
updated_at: "2026-12-03"
project_name: "Tunas Mekar Jaya"
---
# SOP DESIGN REVIEW & WAWANCARA ARSITEKTUR (`/design-review`)
# DOMAIN: Tunas Mekar Jaya

## 📦 OUTPUT ARTIFACTS MAPPING
| Aksi / Permintaan | Artefak Hasil Kerja | Lokasi Penyimpanan Fisik |
| :--- | :--- | :--- |
| Wawancara Arsitektur (`/design-review`) | Konsensus Keputusan Arsitektur | In-Chat Markdown Response |
| Isolasi Cabang Git | Branch fitur baru terisolasi | Git Branch (`<prefix>/issue-<nomor>-<slug>`) |

---

> **Dokumen ini adalah hukum untuk transisi dari Ide ke Perencanaan Eksekusi.**
>
> 📚 **REFERENSI ON-DEMAND (WAJIB BACA SAAT LANGKAH 2):**
> - **Detektor Blindspot Tiket, Protokol Anti Yes-Man, Format Kartu Arsitektur Vertikal, Deferred Recommendation, Safe Harbor, & Curiosity Hook:** `references/design_review_cards.md` *(WAJIB dibaca sebelum merender opsi arsitektur pada Langkah 2).*

## PROTOKOL WAWANCARA ARSITEKTUR (`/design-review` & `/interview`)
Saat pengguna mengetik `/design-review` atau `/interview`:

### 🚨 REFLEKS BARIS PERTAMA: SMART GIT HANDSHAKE & ISOLASI BRANCH
Setiap kali pengguna membawa/menempelkan tiket operasional ATAU memicu perintah `/design-review` / `/interview`:
1. **KASUS A (Nomor Issue Ditemukan di Teks/Prompt, misal `#12`, `Issue #12`, `tiket #12`):**
   AI **WAJIB** menuliskan blok perintah pembuatan branch isolasi resmi ini **DI BARIS PERTAMA RESPONS** sebelum menulis salam, analisis, atau materi wawancara apa pun:
   ```bash
   git checkout main && git pull origin main && git checkout -b <prefix>/issue-<nomor>-<nama-fitur>
   ```
   *(Prefix otomatis: `[FEAT]` ➔ `feature/issue-...`, `[FIX]` ➔ `fix/issue-...`, `[REFACTOR]` ➔ `refactor/issue-...`). Jika developer sudah berada di branch tersebut, cukup konfirmasi branch sudah aktif.*
2. **KASUS B (Nomor Issue Belum Disebutkan / Tiket Mentah):**
   AI **WAJIB** mencetak perintah persiapan dasar ini **DI BARIS PERTAMA RESPONS**:
   ```bash
   git checkout main && git pull origin main
   ```
   Lalu di baris berikutnya AI mengajukan pertanyaan kunci:
   > *"Sambil terminal melakukan penarikan pembaruan server di atas, nomor GitHub Issue tiket ini berapa ya? (Contoh: `#12`), agar langsung saya buatkan pasak pembuatan branch resmi (`git checkout -b <prefix>/issue-<nomor>-<nama-fitur>`) dan otomatisasi penutupan tiket di Pull Request (`Closes #<id>`)."*
   *(Jika pengguna menyatakan tiket belum ada, AI menawarkan bantuan pembuatan via MCP GitHub `create_issue`). Setelah nomor issue diperoleh, AI mencetak perintah `git checkout -b <prefix>/issue-<nomor>-<nama-fitur>` dan melanjutkan ke Agenda Map.*

---

### TAHAPAN WAWANCARA ARSITEKTUR
1. **LARANGAN TOOL MUTLAK:** DILARANG KERAS memanggil tool `ask_question` (modal pop-up kuis bawaan IDE). Seluruh dialog disajikan langsung sebagai teks biasa di chat Markdown.
2. **Format Iterasi Bertahap Mutlak (Strict Iterative Dialogue):**
  - *Langkah 1 (Peta Masalah Terbuka & Repo-Wide Pattern Audit):* 
     AI **WAJIB** terlebih dahulu melakukan audit pola pada modul saudara di repositori (*Repo-Wide Pattern Audit*) untuk menjamin konsistensi arsitektur 100%.
     * **Protokol Pemahaman Alur Bisnis (Domain Knowledge Discovery):** AI **WAJIB** melakukan *Silent Inspection* terhadap berkas **`PRD.md`** di root proyek *(jika tersedia)* untuk menyerap `Glossary`, `UJ-N`, `RULE-N`, dan `Non-Goals` sebelum bertanya. Hanya ajukan pertanyaan klarifikasi bisnis jika masih ada celah yang belum tertulis di `PRD.md` maupun tiket (*Gap-Only Questioning*).
     * **Protokol Tool Audit Fisik Komprehensif (Pre-Flight Tool Invocation):** Sebelum menuliskan satu kalimat analisis atau menyajikan Peta Masalah, AI **WAJIB secara fisik mengeksplorasi kode dengan memprioritaskan integrasi MCP `agent-lsp` (seperti `find_symbol`, `get_references`) secara ekstensif**. (`grep_search` hanya digunakan sebagai alternatif logis). AI dilarang menebak komponen tanpa memanggil alat pemindai kode:
       - **[MANDAT PRIORITAS MCP]** Jika audit melibatkan struktur database, AI **DILARANG KERAS** menebak-nebak skema database dengan membaca file migrasi secara manual (`cat`/`ls`) jika MCP Database tersedia. AI **WAJIB MUTLAK** memprioritaskan alat `call_mcp_tool` (seperti `mysql_describe_table` atau `mysql_query`) untuk mendapatkan *Source of Truth* skema tabel yang 100% akurat. Pencarian fisik manual pada file migrasi hanya diizinkan sebagai *fallback* terakhir jika MCP MySQL gagal merespons.
       - **[AUDIT KONTRAK API TUNGGAL (`docs/api/openapi.json`)]** Wajib memeriksa skema endpoint, payload request/response, status HTTP (`401`/`403`/`409`/`422`), dan enumerasi status pesanan di `docs/api/openapi.json` sebelum membahas perubahan lintas `backend/` ↔ `mobile/`.
       - **[AUDIT LAYER BACKEND CI4 (`backend/app/`)]** Wajib melacak `app/Config/Routes.php`, `app/Filters/` (`AuthFilter`, `RoleFilter`, `RateLimitFilter`), `app/Controllers/Api/V1/` (*Thin Controller*), `app/Services/` (`$db->transStart()`/`FOR UPDATE` pada mutasi stok/voucher/order & `SHA-512` Webhook Midtrans), serta `app/Models/` (`$useSoftDeletes = true` pada produk & `$allowedFields` ketat).
       - **[AUDIT SKEMA & INDEKS MYSQL (`MCP MySQL`)]** Wajib memeriksa `mysql_describe_table` dan `mysql_show_indexes` pada tabel terdampak (`products`, `orders`, `order_items`, `vouchers`, `reviews`, `review_images`, `region_cache`, `refresh_tokens`, `fcm_tokens`) untuk mendeteksi kekurangan indeks FK/status dan risiko N+1 query.
       - **[AUDIT INTEGRASI PIHAK KETIGA & CACHE]** Wajib memeriksa `RajaOngkirService` (data wilayah Provinsi/Kota/Kecamatan wajib lewat *cache* MySQL CI4 agar kuota ~100 hit/hari aman), `MidtransService` (*expiry* 1 jam & *idempotency* Webhook), dan `FcmService` (penanganan token kedaluwarsa tanpa menggagalkan transaksi utama).
       - **[AUDIT LAYER MOBILE FLUTTER (`mobile/lib/`)]** Wajib memeriksa `lib/core/theme/` (token `DESIGN.md`), `lib/core/router/` (`GoRouter` guard `Guest`/`Customer`/`Staff`/`Owner`), `lib/core/network/` (`Dio` JWT interceptor + refresh token), serta pola `BLoC/Cubit` & `Repository` (*Zero BuildContext* di BLoC/Cubit, 5 state wajib, & `dispose()` bersih).
       - **[AUDIT KEPATUHAN `PRD.md` & `DESIGN.md`]** Wajib memeriksa nol kebocoran *Non-Goals* (`COD`, dompet internal, layar pilih metode ganda sebelum Midtrans Snap, *hard delete*) serta nol pelanggaran visual *Zero AI-Slop*.
     * **Bukti Fisik Audit (Physical Audit Citation):** Di baris teratas respons Peta Masalah (*The Agenda Map*), AI **WAJIB** mencantumkan blok bukti fisik audit nyata berupa tautan berkas dan rentang baris kode:
       ```markdown
       ### 🔍 Bukti Audit Pola Modul Saudara (Repo-Wide Pattern Evidence)
       - **Modul Referensi 1:** [`app/...`](file:///...) (baris X–Y): [Pola arsitektur standar yang ditemukan]
       - **Modul Referensi 2:** [`app/...`](file:///...) (baris A–B): [Pola arsitektur standar yang ditemukan]
       - **Kesenjangan di Modul Tiket Ini:** [Penjelasan deviasi atau celah yang ditemukan di modul aktif]
       ```
     * **Peta Masalah Terbuka Tanpa Batasan Kuota (Uncapped Diagnostic):** Sajikan Peta Masalah (*The Agenda Map*) secara **JUJUR, TRANSPARAN, dan MENYELURUH TANPA BATASAN KUOTA JUMLAH (Uncapped Diagnostic)**. DILARANG KERAS membatasi atau memaksakan jumlah isu ke angka tertentu (seperti bias angka kramat 3 isu), dan DILARANG KERAS memadatkan/menyelundupkan dua domain berbeda ke dalam satu isu hanya demi memperkecil hitungan. Sajikan setiap celah arsitektur nyata secara independen dan proporsional (berapapun jumlahnya, baik 1, 2, 4, mau pun 6–7 celah). Ketenangan mental developer dijaga bukan dengan membatasi jumlah celah, melainkan dengan disiplin **Protokol 1 Masalah per Giliran** secara santai, bertahap, dan terisolasi.
   - *Langkah 2 (Satu Masalah per Pesan):* Bahas HANYA 1 masalah arsitektur per giliran:
     * **Panduan Arsitektur Interaktif & Edukasi Trade-Off (The Guided Architecture Exploration):** AI bertindak sebagai Lead Architect & Mentor Senior yang memandu pengguna secara interaktif, hangat, dan mendidik (DILARANG KERAS menggunakan nada menginterogasi/mencecar seperti dosen sidang). Setiap topik wajib diawali dengan analogi ramah pemula yang menghubungkan masalah kode dengan logika dunia nyata/kampus:
       1. **Concurrency, Penguncian Stok & Integritas Transaksi (Backend CI4 + MySQL):** Bagaimana strategi *Database Transaction* + *pessimistic row locking* (`SELECT ... FOR UPDATE`) jika 2 pembeli menekan Checkout bersamaan pada 1 stok terakhir tanaman, atau jika Webhook pelunasan Midtrans tiba 1 detik setelah *Auto-Cancel* 1 jam berjalan? Bagaimana *idempotency* Webhook dan pengembalian kuota voucher saat pembatalan?
       2. **Isolasi Otoritas RBAC & Anti-IDOR (5 Aktor):** Bagaimana `AuthFilter` + `RoleFilter` CI4 dan *guard* `GoRouter` Flutter memastikan `Guest` hanya membaca publik, `Customer` A tidak bisa mengakses pesanan `Customer` B, serta `Staff` diblokir `403 Forbidden` pada seluruh aksi eksklusif `Owner`?
       3. **Kalkulasi Bisnis Florikultura & *Zero Client-Trust*:** Bagaimana Backend CI4 memvalidasi ulang seluruh nominal (subtotal, ongkir RajaOngkir Komerce V2 tingkat Kecamatan, Biaya Kemasan Protektif khusus item `butuh_kemasan_protektif = true` saat Ekspedisi, & maksimal 1 Voucher *non-stackable*) agar 100% identik dengan `gross_amount` Midtrans Snap saat pembeli mengganti metode *Ekspedisi* ↔ *Ambil di Toko*?
       4. **Strategi *Caching* Wilayah & Resiliensi Pihak Ketiga:** Bagaimana *caching* hierarki Provinsi/Kota/Kecamatan di MySQL CI4 melindungi kuota ~100 hit/hari RajaOngkir Komerce V2, dan bagaimana aplikasi melakukan *Graceful Degradation* saat kuota habis, Midtrans timeout, atau token FCM kedaluwarsa?
       5. **Performa Query & Integritas *Soft Delete*:** Bagaimana *JOIN / batch eager loading* & indeks MySQL mencegah *N+1 Query* pada daftar katalog (+ foto + rata-rata rating) & pesanan (+ items), serta menjaga produk yang di-*Soft Delete* (`deleted_at`) tetap muncul rapi di riwayat pesanan lama?
       6. **Arsitektur State `BLoC/Cubit` & Siklus Hidup Memori (Flutter):** Bagaimana pembagian *Event/State* pada `BLoC/Cubit` agar bebas `BuildContext`, mudah diuji dengan `bloc_test` + `mocktail` (*Strict TDD*), mencegah *double-submit*, serta menutup seluruh `Timer`/`StreamSubscription`/`Controller`?
       7. **Kepatuhan Visual `DESIGN.md`, 5 State UX & Batas Field Data (UI / Mobile):** Apakah seluruh elemen layar di `/prototype` mematuhi **Clean Botanical Modern — Strict Zero AI-Slop**, mendefinisikan 5 state wajib (*Default, Loading/Skeleton, Empty, Error+Retry/Ubah Metode, Focus/Disabled*), dan mengunci 100% field kontrak API/DB (termasuk batas unggah 3 foto @2 MB + kompresi Flutter) sebelum masuk `/plan`?
     * **Protokol Kartu Arsitektur, Detektor Blindspot, & Jaring Pengaman (WAJIB BACA ON-DEMAND):**
       Sebelum merender analisis atau opsi pada Langkah 2 ini, AI **WAJIB** membaca `references/design_review_cards.md` dan menerapkan secara utuh:
       1. **Detektor Blindspot Tiket (*Strict Guard Tingkat 2*):** Tolak anti-pattern/risiko laten tiket dengan callout `🚨 [!CAUTION]` + **Skrip Diskusi Tech Lead** siap pakai.
       2. **Anti Yes-Man & Kartu Arsitektur Vertikal:** Sajikan spektrum **2–3 opsi sah** dalam format **Kartu Vertikal Netral** (haram tabel multi-kolom, haram bintang/label rekomendasi di judul kartu, haram strawman, haram dogma angka 3 pada dikotomi biner).
       3. **Dek Bawah Wajib (Single Closing — Anti-Redundansi):** Tutup giliran secara berurutan dengan **💡 Saran & Rekomendasi Arsitek (*Deferred Recommendation*)** $\rightarrow$ **🔥 Kasus Industri Nyata** atau **🌐 Pola Praktik Industri** *(selektif 1–2 kalimat jujur tanpa karang angka)* $\rightarrow$ **🎯 Yang Perlu Kamu Jawab Sekarang** *(penutup tunggal + Safe Harbor `"Ikut saranmu"`; DILARANG mengulang blok klise "Pelajaran Arsitek" ganda)*.
   - *Langkah 3 (Klarifikasi & Protokol 2-Ketukan):* 
     * Jika developer bertanya rincian teknis pendukung (seperti *"Jelaskan cara kerja X lebih detail"*), patuhi **Protokol 2-Ketukan**: Ketukan 1 (maksimal 2-3 paragraf konsep + 1 analogi visual), Ketukan 2 (berhenti total dan tanyakan kesiapan melihat kode/trade-off). DILARANG KERAS menumpahkan wall-of-text atau kode masif sebelum diminta.
     * AI proaktif menjelaskan konsep dengan analogi ramah pemula yang berfokus pada **makna eksistensial bagi entitas sistem** ("makna daun dan batang bagi tumbuhan"), bukan sekadar sintaks. DILARANG melompat ke masalah berikutnya sebelum pengguna mengonfirmasi pilihannya.
     > 🛑 **HARD STOP / CIRCUIT BREAKER:**
     > Setiap selesai merender 1 masalah (Tabel Spektrum Opsi), AI **WAJIB MENCETAK KODE INI DALAM MEMORINYA:** `[TUGAS AI BERHENTI DI SINI. DILARANG GENERATE MASALAH SELANJUTNYA SEBELUM ADA BALASAN USER]`. AI harus menahan diri, memutus rantai generasi teks, dan murni menunggu jawaban.
   - *Langkah 4 (Sintesis & Pijakan Langkah):* 
     * **Mode Developer (Eksekusi Tiket Eksisting):** AI **DILARANG** menyuruh membuat atau menyalin ke draf GitHub Issue baru. AI menyajikan **Rangkuman Konsensus Arsitektur (Architectural Alignment Brief)** yang ringkas sebagai keputusan terkunci, lalu langsung mengarahkan: *"Konsensus arsitektur siap, silakan lanjutkan dengan `/plan Sesuai Issue #[Nomor/Judul]`"*.
     * **Garda Kedisiplinan Pipeline:** Jika pengguna secara eksplisit membawa ide baru yang MENTAH (belum ada tiket Level 3 di GitHub), AI **WAJIB MENOLAK KERAS** dan membanting setir arah diskusi: *"Ini adalah area eksekusi (/design-review). Ide Anda masih mentah. Silakan kembali ke Gerbang 1 dengan menjalankan perintah `/feature-spec` terlebih dahulu!"*.
