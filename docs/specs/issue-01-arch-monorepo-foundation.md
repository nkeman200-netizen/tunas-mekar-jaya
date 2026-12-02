# [TECH SPEC] [ARCH] Issue #1: Inisialisasi Kerangka Monorepo (CI4 + Flutter), Standar JSON & Token Tema, Migrasi 6 Tabel Inti, & Seeder Awal

- **Target GitHub Issue:** #1 ([nkeman200-netizen/tunas-mekar-jaya#1](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/1))
- **Branch Terkait:** `feature/issue-1-monorepo-foundation`
- **Traceability (`PRD.md`):** `[Covers: RULE-1, RULE-4, RULE-12, RULE-15]`
- **Arsip Permanen:** `docs/specs/issue-01-arch-monorepo-foundation.md`
- **Status Revisi Tech Spec:** **Revisi v2** — Seluruh 9 `CRITICAL` (termasuk 3 promosi lintas lensa), 5 `WARNING`, dan 2 `NOTE` dari *Adversarial Plan Review (3 Lensa)* telah ditutup.

---

## 1. Ringkasan Konsensus Arsitektur (Hasil `/project-design-review #1` + Hardening Audit)

Seluruh 4 keputusan arsitektur telah dikunci bersama Tech Lead pada lingkungan lokal terverifikasi (`PHP 8.5.4`, `Composer 2.9.5`, `Flutter 3.47.2`, MySQL `127.0.0.1:3306` dengan database bersih `tunas_mekar_jaya` & `tunas_mekar_jaya_test`):

1. **Skema 6 Tabel Inti MySQL (*Relational Pragmatic*):** `BIGINT UNSIGNED AUTO_INCREMENT` sebagai Primary Key (`store_settings` menggunakan `TINYINT UNSIGNED PRIMARY KEY` non-auto-increment + `CHECK (id = 1)` untuk *single-row guarantee*), `BIGINT UNSIGNED` untuk nominal Rupiah (bebas *floating-point drift* & sinkron `gross_amount` Midtrans IDR), Foreign Key eksplisit (`ON DELETE CASCADE` / `ON DELETE RESTRICT`), kolom wajib `butuh_kemasan_protektif` (`RULE-4`), kolom biologis `NULLABLE` untuk produk non-tanaman, serta `deleted_at` (*Soft Delete*, `RULE-12`).
2. **Error Handling, CORS, & Rate Limiting CI4 (*Native Zero-Infra Hardened*):**
   - `ApiExceptionHandler` global untuk rute `/api/*` dengan guard `! is_cli()` agar `php spark` & PHPUnit tidak crash `CLIRequest`; **tidak pernah** membocorkan HTML, pesan SQL mentah, maupun *stack trace* pada environment apa pun (`development`, `testing`, `production`), sambil menonaktifkan filter `toolbar` pada `api/*`.
   - `RateLimitFilter` berbasis *Fixed-Window Counter* di `Services::cache()` (driver `file` di lokal/testing) dengan key SHA-256 (`'rl_' . hash('sha256', $ip . '|' . $scope)`) agar aman dari karakter `:` pada IPv6 `::1` Windows, `Config\App::$proxyIPs = []`, serta mengekspor header `X-RateLimit-Limit`, `X-RateLimit-Remaining`, dan `Retry-After` (`429`).
   - Filter `'cors'` terdaftar sebelum `'ratelimit'` di `Config\Filters.php` dengan `Config\Cors.php` *fail-closed* (`[]` jika `CORS_ALLOWED_ORIGINS` kosong) dan `$supportsCredentials = false`.
3. **Loading Font `Inter` + `Roboto` di Flutter (*Bundled Local Static Assets*):** Berkas `.ttf` statis resmi dibundel di `mobile/assets/fonts/` via `pubspec.yaml` (tanpa runtime network fetch `google_fonts`) agar 100% *offline-safe*, 0 FOUT, dan bebas error HTTP 400 di `flutter test`.
4. **Error Mapping, Keamanan Transport, & State Management Flutter (*Native Dart 3 `sealed class` + `Equatable`*):** `AppConfig` via `--dart-define` dengan guard *fail-fast* anti-cleartext saat `kReleaseMode`, izin `INTERNET` di `main/AndroidManifest.xml` + `network_security_config.xml` **debug-only**, `DioClient` + `DioErrorMapper` ➔ `AppFailure`, `Repository` mengembalikan `sealed class ApiResult<T>` (`ApiSuccess<T>` | `ApiError<T>`), serta `HealthCheckCubit` dengan *double-submit guard* & *close-safety* (`isClosed`).

---

## 2. Peta Berkas Terdampak (*Blast Radius*)

### A. Berkas Eksisting yang Dijaga / Dimodifikasi Terkendali (Waspada Regresi Epik 0)
- `backend/.env` — **DILARANG DITIMPA / DI-COMMIT** saat *scaffolding* CI4; diverifikasi utuh sebelum dan sesudah merge Windows.
- `backend/writable/secrets/firebase-service-account.json` — **DILARANG DITIMPA / DI-COMMIT**; diverifikasi utuh sebelum dan sesudah merge Windows.
- `backend/.env.example` — Dimodifikasi minimal untuk menambah tepat 2 kunci dokumentasi non-rahasia:
  - `SEED_DEFAULT_PASSWORD = ''` *(kosong di templat; wajib diisi lokal `>= 12` karakter pada `development`/`testing` — seeder bersifat fail-closed)*
  - `CORS_ALLOWED_ORIGINS = 'http://localhost:3000,http://localhost:8080'` *(daftar origin dipisah koma; jika kosong berlaku fail-closed `[]`)*
- `docs/api/openapi.json` — Dimodifikasi terkendali (*Contract-First* di Lapisan 0 setelah pindah branch) untuk menutup 2 cacat kontrak:
  1. Menghapus *double-prefix* `/api/v1/api/v1/health`: mengubah `servers[].url` ke root host (`https://api.tunasmekarjaya.local` & `http://localhost:8080`) sementara `paths` tetap `"/api/v1/health"` (selaras `links.self: "/api/v1/health"`).
  2. Menyelaraskan header cache & error DB pada `GET /api/v1/health`: mengubah `Cache-Control` menjadi `no-store` (karena `timestamp` & ping MySQL *real-time*), mengubah `ETag` menjadi *weak ETag* versi kontrak `W/"health-v1-1.0.0"`, serta menambahkan respons `503` (`SERVICE_UNAVAILABLE`) untuk kegagalan koneksi MySQL di samping `500` (`INTERNAL_SERVER_ERROR`).
- `.gitignore` — Dimodifikasi minimal untuk menambahkan `backend/phpunit.xml` dan `backend/env` (mencegah file lokal/bawaan `appstarter` tak sengaja ter-commit).

### B. Berkas Baru yang Dibuat
- **Backend (`backend/` — CodeIgniter 4):**
  - Kerangka standar CI4 (`composer.json`, `spark`, `phpunit.xml.dist` yang sudah diarahkan ke MySQLi `tunas_mekar_jaya_test`, `public/`, `app/Config/` termasuk `App.php`, `Routes.php`, `Database.php`, `Exceptions.php`, `Filters.php`, `Cors.php`).
  - `app/Database/Migrations/` (6 berkas migrasi berurutan):
    1. `CreateUsersTable.php`
    2. `CreateRefreshTokensTable.php`
    3. `CreateStoreSettingsTable.php`
    4. `CreateCategoriesTable.php`
    5. `CreateProductsTable.php`
    6. `CreateProductImagesTable.php`
  - `app/Database/Seeds/`: `DatabaseSeeder.php`, `UserSeeder.php`, `StoreSettingSeeder.php`, `CatalogSampleSeeder.php`.
  - `app/Models/`: `UserModel.php`, `RefreshTokenModel.php` (`$updatedField = ''`), `StoreSettingModel.php`, `CategoryModel.php`, `ProductModel.php` (`$useSoftDeletes = true`), `ProductImageModel.php`.
  - `app/Traits/ApiResponseTrait.php`
  - `app/Exceptions/DatabaseHealthException.php`, `app/Exceptions/ApiExceptionHandler.php`
  - `app/Filters/RateLimitFilter.php`
  - `app/Services/HealthService.php`
  - `app/Controllers/Api/V1/HealthController.php`
  - `tests/unit/ApiResponseTraitTest.php`, `tests/unit/HealthServiceTest.php`, `tests/feature/HealthEndpointTest.php`, `tests/feature/ErrorHandlingTest.php`, `tests/feature/CoreMigrationSeederTest.php`.
- **Mobile (`mobile/` — Flutter Clean Architecture, `--platforms=android,ios,web`):**
  - `pubspec.yaml`, `assets/fonts/` (6 file `.ttf` statis `Inter` & `Roboto`), `lib/main.dart`, `lib/app.dart`.
  - `android/app/src/main/AndroidManifest.xml` (izin `INTERNET`), `android/app/src/debug/AndroidManifest.xml`, `android/app/src/debug/res/xml/network_security_config.xml` (cleartext dev-only).
  - `lib/core/config/app_config.dart`
  - `lib/core/theme/`: `app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_theme.dart`
  - `lib/core/error/`: `app_failure.dart`, `api_result.dart`, `dio_error_mapper.dart`
  - `lib/core/network/dio_client.dart`
  - `lib/core/router/app_router.dart`
  - `lib/features/health/domain/`: `health_status.dart`, `health_repository.dart`
  - `lib/features/health/data/`: `health_status_model.dart`, `health_repository_impl.dart`
  - `lib/features/health/presentation/`: `cubit/health_check_state.dart`, `cubit/health_check_cubit.dart`, `pages/health_check_page.dart`
  - `test/unit/app_config_test.dart`, `test/unit/app_theme_test.dart`, `test/unit/dio_error_mapper_test.dart`, `test/bloc/health_check_cubit_test.dart`, `test/widget/health_check_page_test.dart`.
  - *(Keputusan YAGNI — `NOTE` Audit):* `flutter_secure_storage` (beserta konfigurasi `minSdk >= 23` & `android:allowBackup="false"`) **ditunda ke `E1-S2`** saat implementasi Auth JWT & Refresh Token agar `E1-S1` tetap ramping tanpa dependensi tak terpakai.

---

## 3. Desain Skema Database Inti (Checklist Tingkat 1 & 2)

```mermaid
erDiagram
    users ||--o{ refresh_tokens : "has many (CASCADE)"
    categories ||--o{ products : "has many (RESTRICT)"
    products ||--o{ product_images : "has many (CASCADE)"

    users {
        bigint id PK
        varchar name
        varchar email UK
        varchar phone
        varchar password_hash
        enum role
        tinyint is_active
        datetime created_at
        datetime updated_at
    }

    refresh_tokens {
        bigint id PK
        bigint user_id FK
        char token_hash UK
        datetime expires_at
        datetime revoked_at
        datetime created_at
    }

    store_settings {
        tinyint id PK
        varchar store_name
        int origin_province_id
        int origin_city_id
        int origin_subdistrict_id
        varchar origin_label
        bigint protective_packaging_fee
        varchar whatsapp_number
        text store_address
        datetime created_at
        datetime updated_at
    }

    categories {
        bigint id PK
        varchar name
        varchar slug UK
        text description
        tinyint is_active
        datetime created_at
        datetime updated_at
    }

    products {
        bigint id PK
        bigint category_id FK
        varchar name
        varchar slug UK
        text description
        bigint price
        int stock
        int weight_grams
        varchar pot_size
        varchar leaf_condition
        varchar growing_medium
        text care_tips
        tinyint butuh_kemasan_protektif
        tinyint is_active
        datetime created_at
        datetime updated_at
        datetime deleted_at
    }

    product_images {
        bigint id PK
        bigint product_id FK
        varchar image_url
        tinyint is_primary
        smallint sort_order
        datetime created_at
        datetime updated_at
    }
```

### Spesifikasi Kolom Presisi per Tabel (DDL Contract)

| Tabel | Kolom Kunci & Tipe Presisi | Constraint / Nullability / Default | Catatan Model CI4 |
| :--- | :--- | :--- | :--- |
| **`users`** | `id BIGINT UNSIGNED AUTO_INCREMENT`, `name VARCHAR(120)`, `email VARCHAR(191)`, `phone VARCHAR(20)`, `password_hash VARCHAR(255)`, `role ENUM('customer','staff','owner')`, `is_active TINYINT(1) UNSIGNED`, `created_at DATETIME`, `updated_at DATETIME` | `PK(id)`, `UNIQUE(email)`, `phone NULL`, `role NOT NULL DEFAULT 'customer'`, `is_active NOT NULL DEFAULT 1`, `INDEX(role, is_active)` | `$useTimestamps = true`; hash wajib `PASSWORD_ARGON2ID` (fallback `PASSWORD_BCRYPT`). |
| **`refresh_tokens`** | `id BIGINT UNSIGNED AUTO_INCREMENT`, `user_id BIGINT UNSIGNED`, `token_hash CHAR(64)`, `expires_at DATETIME`, `revoked_at DATETIME`, `created_at DATETIME` | `PK(id)`, `FK(user_id -> users.id) ON DELETE CASCADE`, `UNIQUE(token_hash)`, `revoked_at NULL`, `INDEX(user_id, expires_at)` | **`$useTimestamps = true; protected $updatedField = '';`** *(mencegah crash `Unknown column 'updated_at'`)*. |
| **`store_settings`** | `id TINYINT UNSIGNED` *(non-auto-increment)*, `store_name VARCHAR(120)`, `origin_province_id INT UNSIGNED`, `origin_city_id INT UNSIGNED`, `origin_subdistrict_id INT UNSIGNED`, `origin_label VARCHAR(255)`, `protective_packaging_fee BIGINT UNSIGNED`, `whatsapp_number VARCHAR(20)`, `store_address TEXT`, `created_at DATETIME`, `updated_at DATETIME` | `PK(id)`, **`CHECK (id = 1)`** *(single-row guarantee)*, `origin_* NULL`, `protective_packaging_fee NOT NULL DEFAULT 0` | `$useAutoIncrement = false`; upsert selalu menarget `id = 1`. |
| **`categories`** | `id BIGINT UNSIGNED AUTO_INCREMENT`, `name VARCHAR(100)`, `slug VARCHAR(120)`, `description TEXT`, `is_active TINYINT(1) UNSIGNED`, `created_at DATETIME`, `updated_at DATETIME` | `PK(id)`, `UNIQUE(slug)`, `description NULL`, `is_active NOT NULL DEFAULT 1`, `INDEX(is_active)` | `$useTimestamps = true`. |
| **`products`** | `id BIGINT UNSIGNED AUTO_INCREMENT`, `category_id BIGINT UNSIGNED`, `name VARCHAR(160)`, `slug VARCHAR(180)`, `description TEXT`, `price BIGINT UNSIGNED`, `stock INT UNSIGNED`, `weight_grams INT UNSIGNED`, `pot_size VARCHAR(60)`, `leaf_condition VARCHAR(120)`, `growing_medium VARCHAR(120)`, `care_tips TEXT`, `butuh_kemasan_protektif TINYINT(1) UNSIGNED`, `is_active TINYINT(1) UNSIGNED`, `created_at DATETIME`, `updated_at DATETIME`, `deleted_at DATETIME` | `PK(id)`, `FK(category_id -> categories.id) ON DELETE RESTRICT`, `UNIQUE(slug)`, `stock NOT NULL DEFAULT 0`, `weight_grams NOT NULL DEFAULT 100`, **`pot_size/leaf_condition/growing_medium/care_tips NULL`** *(untuk produk non-tanaman)*, `butuh_kemasan_protektif NOT NULL DEFAULT 0`, `is_active NOT NULL DEFAULT 1`, `deleted_at NULL`, `INDEX(category_id, is_active, deleted_at)`, `INDEX(price)`, `INDEX(deleted_at)` | `$useSoftDeletes = true`, `$useTimestamps = true`. Seeder **wajib** memakai `withDeleted()` saat cek `slug`. |
| **`product_images`** | `id BIGINT UNSIGNED AUTO_INCREMENT`, `product_id BIGINT UNSIGNED`, `image_url VARCHAR(255)`, `is_primary TINYINT(1) UNSIGNED`, `sort_order SMALLINT UNSIGNED`, `created_at DATETIME`, `updated_at DATETIME` | `PK(id)`, `FK(product_id -> products.id) ON DELETE CASCADE`, `is_primary NOT NULL DEFAULT 0`, `sort_order NOT NULL DEFAULT 0`, `INDEX(product_id, is_primary, sort_order)` | `$useTimestamps = true`. |

### Validasi Database Design Checklist
- **Normalisasi & Anti-God Table:** Master kategori, produk, dan galeri foto dipisah tegas (`categories` ➔ `products` ➔ `product_images`); sesi token dipisah ke `refresh_tokens` (menyimpan SHA-256 `token_hash` 64-hex, bukan token mentah).
- **Integritas Referensial & Rollback Aman:** Urutan migrasi `up()` adalah `users` ➔ `refresh_tokens` ➔ `store_settings` ➔ `categories` ➔ `products` ➔ `product_images`, sehingga urutan `down()` saat `migrate:rollback` berjalan terbalik (`product_images` ➔ `products` ➔ `categories` ➔ `store_settings` ➔ `refresh_tokens` ➔ `users`) tanpa pernah terbentur FK `ON DELETE RESTRICT`/`CASCADE`.
- **Tipe Data Presisi:** Seluruh nominal (`products.price`, `store_settings.protective_packaging_fee`) memakai `BIGINT UNSIGNED` (0 `FLOAT`/`DOUBLE`); kuantitas & berat memakai `INT UNSIGNED` (anti nilai negatif).
- *(Catatan Tingkat 2 MySQL)*: Karena MySQL tidak mendukung *partial unique index* `WHERE deleted_at IS NULL`, kompensasi re-create slug produk terarsip ditangani di Service Layer pada `E2-S1`, sementara `CatalogSampleSeeder` menggunakan `withDeleted()` agar tetap idempoten.

---

## 4. 🎨 Kontrak Antarmuka (Walking Skeleton Verifikasi `E1-S1`)

*(Catatan: Layar `HealthCheckPage` di `E1-S1` adalah layar diagnostik **Walking Skeleton** internal untuk memverifikasi koneksi nyata `mobile/` ↔ `backend/` + token tema `DESIGN.md` sebelum Splash & Beranda dibangun di `E1-S2`/`E2-S3`. Oleh karena itu, tiket fondasi ini dapat langsung masuk ke `/project-tdd` tanpa perlu kanvas Penpot `/prototype`.)*

1. **Field Data yang Sah Tampil:**
   - Nama layanan (`data.service`: `"tunas-mekar-jaya-api"`), versi kontrak (`data.version`: `"1.0.0"`), timestamp server (`data.timestamp` dengan `FontFeature.tabularFigures()`), dan indikator status koneksi (`Belum Diperiksa` / `Terhubung` / `Gagal Terhubung`).
2. **Tombol Aksi, Perilaku Awal, & Endpoint Tujuan:**
   - **Perilaku Awal (*Explicit Manual Trigger*):** Halaman mulai pada state `HealthCheckInitial` (tanpa auto-fetch tersembunyi saat mount) agar seluruh 5 state UI deterministik dan mudah diverifikasi di *widget test*.
   - Tombol utama **"Periksa Koneksi"** / **"Periksa Koneksi Ulang"** (`ElevatedButton` `#000000` / teks `#FFFFFF`, tinggi `>= 44 px`, radius `8 px`, terkunci *disabled* saat state `Loading` + guard `if (state is HealthCheckLoading) return;` di Cubit) ➔ memanggil `HealthCheckCubit.checkHealth()` ➔ `GET /health` *(dengan `baseUrl` `.../api/v1` ➔ `GET /api/v1/health`)*.
3. **Spesifikasi 5 State Wajib (`DESIGN.md`):**
   - **Default / Success:** Kartu latar `#FFFFFF` ber-border `1 px #E5E5E5` (radius `12 px`), label status `state-success` (`#067647`), metadata server rapi dengan `tabularFigures()`.
   - **Loading:** Indikator *loading* / *skeleton* pada area status dengan tombol aksi nonaktif (*double-submit lock*).
   - **Empty / Initial:** Status awal *"Belum memeriksa koneksi server"* + tombol aksi **"Periksa Koneksi"**.
   - **Error:** Pesan empatik dari `AppFailure.message` beraksen `state-danger` (`#B42318`) + tombol **"Coba Lagi"**.
   - **Focus / Disabled:** *Focus ring* `2 px #19499F` dan gaya nonaktif visual eksplisit saat request aktif.
4. **Visual Scope Lock (*Zero AI-Slop* — `RULE-15`):**
   - Terkunci `ThemeMode.light` (`#FFFFFF`), 0 `Color(0xFF...)` *hardcoded* di widget, 0 *badge* dekoratif/emoji hiasan, dan tidak ada komponen navigasi 4 tab/login palsu di `E1-S1`.

---

## 5. Kontrak Modul Inti (Anti *Implicit Knowledge* Tim 3 Orang)

### A. Kontrak `ApiResponseTrait` (`backend/app/Traits/ApiResponseTrait.php`)
- `respondSuccess(mixed $data, string $message = 'OK', int $statusCode = 200, array $links = [], ?array $meta = null): ResponseInterface`
  - Bentuk JSON: `{"status": "success", "message": "...", "data": ..., "links": {...}}` *(tambahkan `"meta": {...}` hanya jika `$meta !== null`)*.
- `respondError(string $code, string $message, int $statusCode = 400, ?array $errors = null): ResponseInterface`
  - Bentuk JSON: `{"status": "error", "code": "...", "message": "...", "errors": null | {...}}` — 100% cocok `ErrorResponse` di `docs/api/openapi.json`.
- `respondPaginated(array $items, int $page, int $perPage, int $total, string $message = 'OK', array $links = []): ResponseInterface`
  - Menghitung `totalPages = $total === 0 ? 0 : (int) ceil($total / $perPage)` dan menyusun blok `meta` persis skema `PaginationMeta` (`page`, `perPage`, `total`, `totalPages`).

### B. Kontrak Font Statis (`mobile/assets/fonts/` & `pubspec.yaml`)
Berkas `.ttf` statis (bukan *variable font*) yang dibundel resmi:
- Keluarga **`Inter`** *(SIL OFL 1.1)*:
  - `assets/fonts/Inter-Regular.ttf` (`weight: 400`)
  - `assets/fonts/Inter-Medium.ttf` (`weight: 500`)
  - `assets/fonts/Inter-SemiBold.ttf` (`weight: 600`)
  - `assets/fonts/Inter-Bold.ttf` (`weight: 700`)
- Keluarga **`Roboto`** *(Apache 2.0)*:
  - `assets/fonts/Roboto-Regular.ttf` (`weight: 400`)
  - `assets/fonts/Roboto-Medium.ttf` (`weight: 500`)

### C. Dataset Minimal Seeder Idempoten (`backend/app/Database/Seeds/`)
- **`UserSeeder`:** 2 akun default (`owner@tunasmekarjaya.local` role `owner`, `staff@tunasmekarjaya.local` role `staff`). Guard **allowlist ketat** `in_array(ENVIRONMENT, ['development', 'testing'], true)` + **fail-closed** `env('SEED_DEFAULT_PASSWORD')` wajib `>= 12` karakter tanpa fallback string di kode sumber.
- **`StoreSettingSeeder`:** Upsert `id = 1`: `store_name = 'Tunas Mekar Jaya'`, `protective_packaging_fee = 10000`, `whatsapp_number = '6281200000000'`, `store_address = 'Cilacap, Jawa Tengah'`, `origin_* = null`.
- **`CatalogSampleSeeder`:** 3 kategori (`tanaman-hias-daun`, `bunga-potong`, `media-pupuk-pot`) + minimal 3 produk sampel yang wajib mencakup:
  1. Minimal 1 tanaman hidup (`monstera-deliciosa`, `butuh_kemasan_protektif = 1`, `pot_size`/`leaf_condition`/`growing_medium`/`care_tips` terisi) + 1 baris `product_images` (`is_primary = 1`, `image_url = '/assets/samples/monstera-deliciosa.jpg'`).
  2. Minimal 1 bunga potong (`bouquet-mawar-putih`, `butuh_kemasan_protektif = 1`) + 1 baris `product_images`.
  3. Minimal 1 produk non-tanaman (`media-tanam-sekam-bakar-5kg`, `butuh_kemasan_protektif = 0`, seluruh kolom biologis `NULL` untuk membuktikan `RULE-4` & nullability) + 1 baris `product_images`.
  - Cek duplikasi produk **WAJIB** memakai `ProductModel::withDeleted()->where('slug', ...)->first()`.

---

## 6. Urutan Implementasi *Bottom-Up* (Strict TDD: Red ➔ Green ➔ Refactor)

### Lapisan 0 — Branch Isolasi, Contract-First OpenAPI, & Scaffolding Monorepo Aman
1. **Langkah 0.0 — Kunci Branch Kerja (WAJIB PERTAMA):**
   - Verifikasi `git branch --show-current`; jika masih di `main`, jalankan `git checkout -b feature/issue-1-monorepo-foundation` sebelum mengubah berkas apa pun.
2. **Langkah 0.1 — Sinkronisasi Kontrak & Hygiene (Contract-First):**
   - Perbarui `docs/api/openapi.json`: rapikan `servers[].url` root host (hapus double-prefix `/api/v1/api/v1/health`), ubah header `GET /api/v1/health` ke `Cache-Control: no-store` & `ETag: W/"health-v1-1.0.0"`, serta tambahkan skema respons `503` (`SERVICE_UNAVAILABLE`).
   - Perbarui `backend/.env.example` (tambah `SEED_DEFAULT_PASSWORD = ''` & `CORS_ALLOWED_ORIGINS`) dan `.gitignore` (tambah `backend/phpunit.xml` & `backend/env`).
3. **Langkah 0.2 — Backend CI4 Aman di Windows (Staging Directory + Non-Destructive Merge):**
   - Catat keberadaan & ukuran/hash `backend/.env` dan `backend/writable/secrets/firebase-service-account.json`.
   - Jalankan `composer create-project codeigniter4/appstarter .tmp-ci4-scaffold --no-interaction`.
   - Merge non-destruktif di PowerShell Windows (tidak menimpa aset Epik 0 & tidak menyalin `env`/`.gitignore` bawaan starter):
     `robocopy .tmp-ci4-scaffold backend /E /XC /XN /XO /XF .env .env.example env .gitignore` *(validasi `$LASTEXITCODE -lt 8`)*.
   - Hapus direktori `.tmp-ci4-scaffold`, pastikan `backend/env` tidak ada, dan verifikasi `backend/.env` & `backend/writable/secrets/firebase-service-account.json` 100% utuh & terabaikan Git.
   - Konfigurasikan `backend/phpunit.xml.dist` **dan** `backend/app/Config/Database.php` (`$tests` group) agar memakai driver `MySQLi` menuju database terisolasi `tunas_mekar_jaya_test` (`127.0.0.1:3306`, **bukan** `SQLite3 :memory:`).
   - Verifikasi `php spark --version` dan `vendor/bin/phpunit` berjalan bersih pada **PHP 8.5.4**.
4. **Langkah 0.3 — Mobile Flutter (`--platforms=android,ios,web`), Manifest Android, & Bundled Fonts:**
   - Jalankan `flutter create --org id.tunasmekarjaya --project-name tunas_mekar_jaya --platforms=android,ios,web mobile`.
   - Tambahkan dependensi di `mobile/pubspec.yaml`: `flutter_bloc`, `equatable`, `dio`, `go_router`; dev dependencies: `bloc_test`, `mocktail` *(tanpa `flutter_secure_storage`, ditunda ke `E1-S2`)*.
   - Tambahkan `<uses-permission android:name="android.permission.INTERNET" />` di `mobile/android/app/src/main/AndroidManifest.xml`, serta buat `mobile/android/app/src/debug/res/xml/network_security_config.xml` (cleartext khusus `10.0.2.2`, `localhost`, `127.0.0.1`) yang hanya direferensikan oleh `mobile/android/app/src/debug/AndroidManifest.xml`.
   - Pasang 6 berkas `.ttf` statis `Inter` & `Roboto` ke `mobile/assets/fonts/` dan daftarkan bobotnya di `mobile/pubspec.yaml`.

### Lapisan 1 — Fondasi Data, 6 Migrasi Inti, Model, & Seeder Idempoten (`backend/`)
1. **[TDD Red ➔ Green]** Tulis `tests/feature/CoreMigrationSeederTest.php` terlebih dahulu untuk menguji:
   - Assertion keamanan DB uji: `assertSame('tunas_mekar_jaya_test', db_connect()->getDatabase())`.
   - Siklus penuh `migrate:rollback` ➔ `migrate` berhasil tanpa error FK.
   - Keberadaan 6 tabel + kolom kritikal (`products.butuh_kemasan_protektif`, `products.deleted_at`, nullability kolom biologis non-tanaman, `users.role`, `refresh_tokens.token_hash`).
   - `RefreshTokenModel::insert()` berhasil tanpa error `Unknown column 'updated_at'`.
   - `UserSeeder` menolak (`RuntimeException`) jika `SEED_DEFAULT_PASSWORD` kosong / `< 12` karakter.
   - Idempotensi `DatabaseSeeder`: menjalankan seeder **2 kali berturut-turut** (termasuk setelah 1 produk sampel di-*soft-delete*) tidak memicu `Duplicate entry` dan jumlah baris tetap konstan.
   - Verifikasi password akun `owner@tunasmekarjaya.local` & `staff@tunasmekarjaya.local` tersimpan dalam hash `PASSWORD_ARGON2ID`/`BCRYPT` (`password_verify() === true`).
2. Implementasikan 6 file migrasi (`declare(strict_types=1);`), 6 Model CI4, serta `UserSeeder`, `StoreSettingSeeder`, `CatalogSampleSeeder`, dan `DatabaseSeeder`.

### Lapisan 2 — Standar JSON (`ApiResponseTrait`), `ApiExceptionHandler`, & `HealthService` (`backend/`)
1. **[TDD Red ➔ Green]** Tulis `tests/unit/ApiResponseTraitTest.php`, `tests/unit/HealthServiceTest.php`, dan `tests/feature/ErrorHandlingTest.php`:
   - `ApiResponseTrait`: verifikasi `respondSuccess`, `respondError`, dan `respondPaginated` (`PaginationMeta` termasuk kasus `total = 0` ➔ `totalPages = 0`).
   - `HealthService::check()` (dengan injeksi konstruktor `?\Closure $dbPinger = null` atau `?BaseConnection $db = null` yang default memakai `db_connect()` aktif): mengembalikan payload valid (`service`, `version`, `timestamp` ISO-8601) saat ping sukses, dan melempar `DatabaseHealthException` (pesan aman tanpa kredensial/host DB) saat ping gagal.
   - `ErrorHandlingTest`: rute `/api/v1/tidak-ada` ➔ HTTP `404` JSON `ErrorResponse` (`code: "NOT_FOUND"`), method salah ➔ HTTP `405` JSON, error internal ➔ HTTP `500` JSON (`code: "INTERNAL_SERVER_ERROR"`) **0 HTML, 0 stack trace, 0 pesan SQL bahkan saat `CI_DEBUG=true`**, serta tidak ada kebocoran header `DebugToolbar`.
2. Implementasikan `ApiResponseTrait.php`, `DatabaseHealthException.php`, `HealthService.php`, `ApiExceptionHandler.php`, daftarkan guard `! is_cli()` di `Config\Exceptions::handler()`, dan kecualikan `toolbar` pada `api/*` di `Config\Filters.php`.

### Lapisan 3 — CORS, `RateLimitFilter` (IPv6-Safe), & `GET /api/v1/health` (`backend/`)
1. **[TDD Red ➔ Green]** Tulis `tests/feature/HealthEndpointTest.php`:
   - `GET /api/v1/health` ➔ HTTP `200`, struktur JSON 100% cocok `HealthResponse`, header `Cache-Control: no-store`, `ETag: W/"health-v1-1.0.0"`, `X-RateLimit-Limit`, dan `X-RateLimit-Remaining` (berkurang akurat tiap request).
   - Verifikasi aman terhadap IP IPv6 `::1` di Windows `FileHandler` cache (0 `InvalidArgumentException`).
   - Simulasi melewati limit (memakai parameter argumen limit kecil / loop pada cache terisolasi) ➔ HTTP `429`, header `Retry-After`, `X-RateLimit-Remaining: 0`, body `ErrorResponse` (`code: "RATE_LIMIT_EXCEEDED"`).
   - Verifikasi preflight CORS (`OPTIONS /api/v1/health`): origin terdaftar mendapat header CORS valid (`Access-Control-Allow-Credentials` tidak `true`); origin tak terdaftar ditolak (*fail-closed*).
   - `setUp()` membersihkan cache rate-limit agar seluruh skenario 100% deterministik.
2. Implementasikan `Config\App::$proxyIPs = []`, `Config\Cors.php` (*fail-closed* dari `CORS_ALLOWED_ORIGINS`), `RateLimitFilter.php` (SHA-256 key `ip|scope` + *Fixed-Window Counter* `Services::cache()`), daftarkan filter `'cors'` **sebelum** `'ratelimit'` pada `api/*` di `Config\Filters.php`, dan daftarkan `GET /api/v1/health` ➔ `HealthController::index()`.

### Lapisan 4 — Fondasi Core, Theme, Network, & `HealthCheckCubit` (`mobile/`)
1. **[TDD Red ➔ Green]** Tulis unit test & BLoC test terlebih dahulu:
   - `test/unit/app_config_test.dart`: default `http://10.0.2.2:8080/api/v1` (normalisasi trailing slash) + **fail-fast `StateError`** bila `isReleaseMode == true` dan URL memakai `http://`.
   - `test/unit/app_theme_test.dart`: `ThemeData.brightness == Brightness.light`, `scaffoldBackgroundColor == AppColors.canvasBg`, `AppTypography.price` memiliki `FontFeature.tabularFigures()`.
   - `test/unit/dio_error_mapper_test.dart`: timeout, offline, 404, 422 (`errors` map), 429 (`RATE_LIMIT_EXCEEDED`), 500/503, dan respon non-JSON HTML (anti `FormatException`).
   - `test/bloc/health_check_cubit_test.dart`: urutan `Loading -> Success`, `Loading -> Failure`, *double-submit guard* (panggilan kedua saat `Loading` diabaikan — `repository.getHealth()` hanya dipanggil 1x), serta *close-safety* (`cubit.close()` sebelum future selesai tidak melempar `StateError`).
2. Implementasikan `AppConfig`, `AppColors`, `AppTypography`, `AppSpacing`, `AppTheme`, `AppFailure`, `ApiResult<T>`, `DioErrorMapper`, `DioClient`, serta lapisan domain/data/cubit `health` (`dio.get('/health')`).

### Lapisan 5 — UI Walking Skeleton & `GoRouter` (`mobile/`)
1. **[TDD Red ➔ Green]** Tulis `test/widget/health_check_page_test.dart` untuk memverifikasi seluruh 5 state wajib (`Initial`, `Loading` + tombol nonaktif, `Success` menampilkan service/version/timestamp, `Failure` menampilkan pesan error + tombol *Coba Lagi* memicu `checkHealth()`).
2. Implementasikan `AppRouter`, `HealthCheckPage`, `TunasMekarJayaApp` (`ThemeMode.light` terkunci di `lib/app.dart`), dan `lib/main.dart`.

### Lapisan 6 — Verifikasi Otomatis Penuh & Panduan *Atomic Commits*
- **Verifikasi Backend:**
  - `cd backend && php spark migrate && php spark db:seed DatabaseSeeder && php spark db:seed DatabaseSeeder` *(uji 2x idempoten dengan `SEED_DEFAULT_PASSWORD` lokal)*.
  - `cd backend && vendor/bin/phpunit` *(Exit Code 0, 100% hijau pada `tunas_mekar_jaya_test`)*.
- **Verifikasi Mobile:**
  - `cd mobile && flutter analyze && flutter test` *(0 issues, Exit Code 0, 100% hijau)*.
- **Verifikasi Hygiene & Panduan Atomic Commits (untuk kemudahan review Kelompok 5):**
  - Verifikasi `git status` memastikan 0 berkas rahasia (`backend/.env`, `backend/phpunit.xml`, `backend/env`, `firebase-service-account.json`) ikut ter-stage.
  - Pecah commit di `feature/issue-1-monorepo-foundation` menjadi 3 commit atomik:
    1. `chore(repo): scaffold CI4 & Flutter skeleton, sync openapi contract, and harden gitignore`
    2. `feat(backend): add 6 core migrations, idempotent seeders, JSON error handler, rate limiter, and health API`
    3. `feat(mobile): add Light Mode theme tokens, Dio error mapper, ApiResult, and HealthCheck walking skeleton`

---

## 7. Sisi Gelap & Biaya Laten (*Trade-Off Disclosure*)

1. **Kompatibilitas PHP 8.5.4 di Ekosistem CI4:** PHP `8.5.4` tergolong sangat baru; beberapa paket dependensi pihak ketiga lama bisa memunculkan *deprecation notice* di PHPUnit. Solusi: kunci versi `codeigniter4/framework` dan `phpunit/phpunit` terbaru yang kompatibel penuh dengan PHP 8.5 saat langkah Lapisan 0.
2. **Ukuran Aset APK (+0.6–1 MB):** Membundel 6 berkas `.ttf` statis `Inter` & `Roboto` menambah ukuran APK secara moderat sebagai harga yang wajar demi *offline-first*, 0 FOUT, dan `flutter test` bebas error jaringan.
3. **Fixed-Window Rate Limit Berbasis File Cache (Single-Node):** Counter berbasis `Services::cache()` (`file` driver) cepat, deterministik, dan bebas *infra* eksternal untuk lokal & demo UAS, namun memiliki kelemahan klasik *boundary burst* dan hanya cocok untuk single-node (saat produksi multi-node cukup pindah driver cache ke Redis tanpa mengubah logika `RateLimitFilter`).
4. **Konfigurasi `--dart-define` Multi-Device & Guard HTTPS Release:** Saat berpindah target dari Android Emulator (`10.0.2.2:8080`) ke Chrome (`localhost:8080`) atau HP fisik (`192.168.x.x:8080`), developer perlu menyertakan `--dart-define=API_BASE_URL=...` (dan menambah IP LAN ke `debug/res/xml/network_security_config.xml` bila menguji di HP fisik via HTTP). Pada build rilis, URL wajib `https://` atau aplikasi akan *fail-fast* demi mencegah kebocoran JWT.
