# ONBOARDING & SETUP TOOLCHAIN — TUNAS MEKAR JAYA

> 🧰 **Buku Panduan Setup Lingkungan Lokal — Kelompok 5 (D3 Teknik Informatika PNC)**  
> **Proyek:** Tunas Mekar Jaya (*Monorepo:* `mobile/` Flutter `BLoC/Cubit` + `backend/` CodeIgniter 4 REST API + MySQL/MariaDB)  
> **Rujukan Utama:** [PRD.md](./PRD.md) | [DEVELOPMENT_ROADMAP.md](./DEVELOPMENT_ROADMAP.md) | [.agents/rules/ARCHITECTURE.md](./.agents/rules/ARCHITECTURE.md) | [.agents/rules/DESIGN.md](./.agents/rules/DESIGN.md)  
> **Eksekusi:** Jalankan panduan ini **1× pada Epik 0 (*Bootstrap Lingkungan*)** di setiap laptop anggota tim agar tidak ada drama *"di laptopku jalan, di laptopmu error"*.

---

## ✅ Checklist Cepat Prasyarat Sistem

Verifikasi seluruh runtime inti di terminal (PowerShell / Bash) sebelum masuk Epik 1:

```bash
python --version      # Wajib >= 3.8 (untuk skrip deterministik FORGE — 0 pip install)
node -v               # Wajib >= 18 LTS (untuk server MCP & Playwright opsional)
php -v                # Wajib >= 8.1 (untuk CodeIgniter 4 + PHPUnit)
composer -V           # Package manager PHP (firebase/php-jwt, midtrans-php, phpunit)
flutter --version     # Flutter SDK stabil (Dart + flutter test + bloc_test)
mysql --version       # MySQL / MariaDB lokal (Laragon / XAMPP / MySQL Server)
git --version         # Git untuk Trunk-Based / GitHub Flow
```

---

## 1. Runtime Python 3.8+ — Wajib di 100% Proyek *(0 `pip install`)*

Seluruh skrip deterministik FORGE di `.agents/skills/` (`classify_blast_radius.py`, `api_linter.py`, `breaking_change_detector.py`, `api_scorecard.py`, `finish_lint.py`, `state_matrix_checker.py`, `design_token_generator.py`, `changelog_generator.py`, serta validator `validate_constitution.py`) dibangun menggunakan **Python Standard Library murni**.

- **Cek Instalasi:**
  ```bash
  python --version
  ```
- **Jika Belum Terpasang:**
  - **Windows (PowerShell):**
    ```powershell
    winget install Python.Python.3.12
    ```
    *(Jika memasang lewat installer grafis `python.org`, pastikan mencentang **"Add Python to PATH"** lalu buka ulang terminal).*
  - **macOS (Homebrew):**
    ```bash
    brew install python3
    ```
- **Penting:** Anda **TIDAK PERLU menjalankan `pip install` apa pun** untuk seluruh skrip FORGE.

---

## 2. Kontrak Backend REST API — OpenAPI Spec (`docs/api/openapi.json`)

Karena `backend/` (**CodeIgniter 4**) dan `mobile/` (**Flutter**) berbagi satu Monorepo, seluruh endpoint `/api/v1/*` dikunci tunggal melalui **`docs/api/openapi.json`** dan diaudit oleh skrip `api_linter.py`, `breaking_change_detector.py`, dan `api_scorecard.py`.

- **Jalur Utama untuk CodeIgniter 4 (Tanpa Package Tambahan):**  
  AI menjaga dan menyinkronkan berkas **`docs/api/openapi.json`** secara langsung pada setiap tiket yang menambah atau mengubah endpoint CI4 *(baseline kosong/awal dibuat pada Epik 0)*.
- **Jalur Opsional (Ekspor Otomatis dari Anotasi PHP):**  
  Jika tim ingin mengekspor OpenAPI langsung dari atribut PHP di `backend/app/Controllers/Api/V1/`:
  ```bash
  cd backend
  composer require zircote/swagger-php
  vendor/bin/openapi app/Controllers/Api -o ../docs/api/openapi.json
  ```

---

## 3. Setup 6 Panca Indera MCP, Playwright, Penpot & Kalibrasi `DESIGN.md`

Salin blok server dari [.agents/mcp_config.json](./.agents/mcp_config.json) ke konfigurasi MCP IDE Antigravity lokal Anda, lalu isi kredensial lokal pada mesin masing-masing (**DILARANG KERAS** menaruh password/token asli di `.agents/mcp_config.json` yang di-commit ke Git!).

### 3.1 Kredensial MCP Lokal (`MySQL` & `GitHub`)
1. **MCP MySQL:** Buat database lokal `tunas_mekar_jaya` dan database uji terpisah `tunas_mekar_jaya_test`, lalu isi `MYSQL_USER` dan `MYSQL_PASS` lokal di konfigurasi MCP IDE Anda.
2. **MCP GitHub:** Buat *Personal Access Token (Classic / Fine-Grained)* dengan izin `repo` & `issues`, lalu pasang pada `GITHUB_PERSONAL_ACCESS_TOKEN` di konfigurasi MCP IDE Anda agar AI bisa menerbitkan Issue (`/edeate`) dan Pull Request (`/audit`) atas persetujuan Anda.
3. **Agent-LSP:** Pastikan *language server* **Dart/Flutter** dan **PHP (Intelephense / PHPactor)** aktif di IDE agar `find_symbol` dan `get_diagnostics` bekerja presisi.

### 3.2 Playwright Visual Smoke *(Opsional — Preview Flutter Web & Swagger UI)*
Digunakan bila tim menguji pratinjau browser via `flutter run -d chrome` atau Swagger UI:
```bash
npm install -D @playwright/test
npx playwright install chromium
```
> 🛡️ **Garansi *Graceful Fallback*:** Jika laptop salah satu anggota tim belum memasang Playwright / Chromium, gerbang `/audit` **tidak akan rusak atau memblokir PR secara tidak adil**—AI otomatis beralih ke inspeksi kode statis + `flutter test` widget verification.

### 3.3 Penpot MCP (`penpot/penpot-mcp`) & Ekspor Manual Desain Figma UTS
1. **Ekspor 1× Desain Figma ke Penpot (oleh Lead/UI Lead):**  
   Buka file Figma `WireframeKelompok5` ➔ `Shift + I` (*Resources*) ➔ tab **Plugins** ➔ jalankan **"Penpot Exporter"** ➔ unduh file ekspor ➔ masuk ke `design.penpot.app` ➔ menu `...` pada *Projects/Drafts* ➔ **"Import Penpot files"**.
2. **Menyalakan Server Lokal Penpot MCP (Saat Sesi `/prototype`):**
   ```bash
   # Di direktori repositori penpot-mcp lokal Anda:
   npm run start:all
   ```
   Buka kanvas Penpot di browser, jalankan plugin **Penpot MCP**, dan pastikan status indikatornya bertuliskan **"Connected"** (`http://localhost:4401/mcp`).
3. **Tabel Troubleshooting Cepat Penpot MCP:**

| Gejala Masalah | Penyebab Umum | Solusi Cepat |
| :--- | :--- | :--- |
| Plugin Penpot terus *"Disconnected"* | Port WebSocket diblokir firewall lokal | Izinkan akses lokal pada port **`4400`, `4401`, dan `4402`** di Windows Defender Firewall. |
| Koneksi `localhost` ditolak browser | Proteksi privasi browser (mis. Brave Shield) | Matikan **Brave Shield** khusus untuk `design.penpot.app` dan izinkan *localhost access* di pengaturan situs. |
| AI gagal memanggil `execute_code` | Server belum aktif atau tab kanvas tertutup | Pastikan terminal `npm run start:all` masih berjalan dan file kanvas Penpot terbuka aktif di browser. |

### 3.4 Alat Bantu Opsional 1× Kalibrasi `DESIGN.md` *(Khusus UI Lead di Epik 0)*
Ketua / UI Lead dapat secara opsional menggunakan `nextlevelbuilder/ui-ux-pro-max-skill` **1 kali saja pada Epik 0** untuk membantu menyempurnakan kalibrasi final [.agents/rules/DESIGN.md](./.agents/rules/DESIGN.md) dan `docs/design/design-tokens.css` (tetap setia pada **Clean Botanical Modern — Strict Zero AI-Slop**). Anggota tim lain **tidak perlu** menginstal alat bantu ini setelah `DESIGN.md` di-commit ke Git.

---

## 4. Kredensial Sandbox Pihak Ketiga & Keamanan `.env`

Pada Epik 0, siapkan berkas `backend/.env` (disalin dari `backend/.env.example`) dan pastikan `.env` tercatat di `.gitignore`. Variabel rahasia wajib hidup eksklusif di Backend CI4 (**HARAM** di-hardcode di Flutter `mobile/`):

```ini
# Database MySQL Lokal & Testing
database.default.hostname = 127.0.0.1
database.default.database = tunas_mekar_jaya
database.default.username = root
database.default.password =

# Autentikasi JWT (firebase/php-jwt)
JWT_SECRET = "ganti_dengan_string_acak_minimal_32_karakter"
JWT_ACCESS_TTL = 900
JWT_REFRESH_TTL = 604800

# Midtrans Sandbox (Gratis — Daftar di dashboard.sandbox.midtrans.com)
MIDTRANS_IS_PRODUCTION = false
MIDTRANS_SERVER_KEY = "SB-Mid-server-REPLACE_ME"
MIDTRANS_CLIENT_KEY = "SB-Mid-client-REPLACE_ME"

# RajaOngkir Komerce API V2 (Free Tier ~100 hit/hari — WAJIB cache wilayah di MySQL!)
RAJAONGKIR_API_KEY = "REPLACE_ME_KOMERCE_KEY"
RAJAONGKIR_BASE_URL = "https://rajaongkir.komerce.id/api/v1"

# Firebase Cloud Messaging (FCM — Epik 3)
FCM_PROJECT_ID = "tunas-mekar-jaya-fcm"
FCM_CREDENTIALS_PATH = "writable/secrets/firebase-service-account.json"
```

---

## 5. Literasi *Adversarial Reviewer Sub-Agent* *(0 Instalasi)*

Pada tiket berisiko **Medium/High** (Autentikasi JWT/RBAC, Migrasi/Mutasi Database, Checkout/Stok/Midtrans/Voucher, State BLoC kompleks, atau *Blast Radius* $\ge 4$ berkas) maupun saat Anda secara eksplisit memicu flag `--adversarial` pada `/plan` dan `/audit`, AI akan secara otomatis memanggil **Sub-Agent Read-Only bawaan IDE** (`invoke_subagent`) untuk meninjau celah sistem dari 3 lensa kritis (**Saboteur**, **New Hire**, dan **Security Auditor**), lalu menerjemahkan temuannya kembali ke dalam bahasa ramah Mentor. **Tidak ada instalasi, API key, atau konfigurasi tambahan apa pun** yang perlu disiapkan oleh tim; apabila dijalankan di IDE yang belum mendukung sub-agent, sistem secara otomatis masuk ke mode ***Graceful Fallback* sekuensial** tanpa menimbulkan error.

---

## 6. Alur Mulai Kerja Anggota Tim (Hari Pertama)

1. **Verifikasi Konstitusi Aktif di Antigravity:** Buka **Antigravity ➔ Customizations ➔ Installed ➔ Rules** untuk memastikan 4 rule `always_on` (`00-router`, `MASTER_RULES`, `PERSONA_MENTOR`, `META_RULES`) dan 3 rule `model_decision` (`ARCHITECTURE`, `DESIGN`, `GIT_WORKFLOW`) terbaca resmi.
2. **Selesaikan Epik 0 (1× oleh Lead — *Bypass SOP*):** Jalankan verifikasi checklist di atas, buat baseline `docs/api/openapi.json`, kalibrasi final `DESIGN.md`, siapkan `.env.example`, lalu commit ke `main`.
3. **Anggota Tim Baru *Clone / Pull*:** Jalankan `git pull origin main`, verifikasi prasyarat pada bagian atas panduan ini, lalu panggil perintah **`/explore`** 1× untuk tur pedagogi codebase.
4. **Mulai Siklus Fitur (Epik 1 s.d. Epik 3):** Ambil 1 item dari [DEVELOPMENT_ROADMAP.md](./DEVELOPMENT_ROADMAP.md) ➔ `/edeate` ➔ `/grill-me` (buka branch dari `main`) ➔ `/plan` ➔ `/prototype` *(jika ada UI)* ➔ `/tdd` (*Red*) ➔ `/execute` (*Green/Refactor*) ➔ `/audit` (*Hard-Block*) ➔ PR + *Approval* Manual rekan tim!
