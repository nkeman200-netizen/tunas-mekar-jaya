# [TECH SPEC] [FEAT] Issue #8: Backend API Profil, Cache Wilayah RajaOngkir V2, Buku Alamat, & Bantuan Publik (E1-S3a)
- **Target GitHub Issue:** #8
- **Branch Terkait:** `feature/issue-8-backend-profile-address-help`
- **Traceability (`PRD.md`):** `[Covers: FR-5, FR-6, FR-7, RULE-9, DEC-16]`
- **Prasasti Epik:** `docs/epics/e1-s3-profile-address-help.md`
- **Arsip Permanen:** `docs/specs/issue-08-feat-backend-profile-address-help.md`

---

## 1. Gambaran Umum, Analogi, & Alur Sistem
Tiket ini membangun seluruh fondasi REST API Backend (CodeIgniter 4 + MySQL) untuk Epik `E1-S3`: pembaruan biodata profil pengguna, penyediaan hierarki wilayah RajaOngkir Komerce V2 yang di-*cache* di MySQL, pengelolaan Buku Alamat multi-lokasi (`<= 10` alamat/akun) dengan status Alamat Utama atomik, serta info kontak WhatsApp toko publik untuk Halaman Bantuan (`Guest` & `Customer`).

> **Analogi Sistem:** Bayangkan `region_cache` adalah **kulkas stok lokal** agar kios tidak bolak-balik ke pasar induk RajaOngkir (~100 hit/hari), sedangkan `user_addresses` adalah **buku catatan pelanggan** yang menyalin langsung nama Provinsi/Kota/Kecamatan terverifikasi (*snapshot*) dan selalu mengunci kartu anggota pelanggan (`users.id FOR UPDATE`) sebelum mengganti, menambah, atau menghapus "Alamat Utama" agar tidak pernah terjadi *gap-lock deadlock*, lebih dari 10 alamat, atau nol alamat utama saat pelanggan masih punya alamat tersisa.

### Diagram Relasi Database (`erDiagram`)

```mermaid
erDiagram
    users ||--o{ user_addresses : "owns (max 10, ON DELETE CASCADE)"
    users {
        BIGINT id PK
        VARCHAR name
        VARCHAR email UK
        VARCHAR phone
        ENUM role
        TINYINT is_active
        INT token_version
    }
    user_addresses {
        BIGINT id PK
        BIGINT user_id FK
        VARCHAR label
        VARCHAR recipient_name
        VARCHAR recipient_phone
        INT province_id
        VARCHAR province_name
        INT city_id
        VARCHAR city_name
        INT subdistrict_id
        VARCHAR subdistrict_name
        VARCHAR postal_code
        TEXT full_address
        VARCHAR handling_notes
        TINYINT is_default
        DATETIME created_at
        DATETIME updated_at
    }
    region_cache {
        BIGINT id PK
        ENUM region_type "UNIQUE(region_type, region_id)"
        INT region_id
        INT parent_id "INDEX(region_type, parent_id)"
        VARCHAR name
        DATETIME cached_at
    }
    store_settings {
        TINYINT id PK "CHECK (id = 1)"
        VARCHAR store_name
        VARCHAR whatsapp_number
        TEXT store_address
    }
```

### Sisi Gelap & Biaya Laten (*Trade-Off Disclosure*)
1. **Ketergantungan Kredensial Sandbox saat *Cache Miss* Pertama:** Karena memakai pola *Cache-Aside On-Demand* (tanpa *pre-seed* nasional), pengujian manual *live* di dev membutuhkan `RAJAONGKIR_API_KEY` valid di `backend/.env` pada *hit* pertama per provinsi/kota. Dimigasi dengan `RegionGatewayInterface` (*mockable* di PHPUnit offline), *fail-fast* pada placeholder `REPLACE_ME_KOMERCE_API_KEY`, pencegahan *cache penetration* (parent ID divalidasi sebelum menembak API), serta *stale-if-error* fallback.
2. **Kontrak *Hard Delete* ke `E2-S4`:** Karena `user_addresses` memakai *Hard Delete* demi menjaga integritas *single-primary* tanpa kompleksitas *partial index*, tiket `E2-S4` (Checkout) nanti **wajib** menyalin *snapshot* alamat tujuan ke tabel `orders` dan dilarang keras bergantung pada FK ketat ke `user_addresses`.
3. **Kewajiban UI `E1-S3b` untuk Toggle Utama (`1A`):** Karena `PUT /api/v1/addresses/{id}` menolak eksplisit (`422`) upaya menonaktifkan langsung `is_default: false` pada alamat yang sedang utama, UI edit alamat `E1-S3b` wajib mengunci toggle utama saat mengedit alamat utama dan memindahkan status utama lewat aksi `Set Default`.

---

## 2. Peta Berkas Terdampak (*Blast Radius*)

### A. Berkas Eksisting yang Dimodifikasi *(Waspada Regresi)*
1. `docs/api/openapi.json` — Menambah tag `Profile`, `Regions`, `Addresses`, `Store` dan 12 operasi endpoint V1 beserta skema DTO & error (`400`, `401`, `403`, `404`, `422`, `429`, `503`).
2. `backend/app/Config/Services.php` — Menambah factory `regionGateway()`, `regionService()`, `profileService()`, `addressService()`, dan `storeHelpService()`.
3. `backend/app/Config/Routes.php` — Mendaftarkan rute `/profile`, `/regions/*`, `/addresses*` (`(:num)`), dan `/store/help` dengan urutan filter eksplisit.
4. `backend/app/Config/Exceptions.php` — Mengisi `$sensitiveDataInTrace` sebagai *defense-in-depth* masking rahasia environment.
5. `backend/app/Controllers/Api/V1/AuthController.php` — Memakai `JsonRequestValidationTrait` (`trimStringFields` vs `rawStringFields`) & helper autentikasi/no-store bersama tanpa mengubah semantik spasi password.
6. `backend/tests/feature/CoreMigrationSeederTest.php` — Memastikan daftar migrasi dan rollback tetap kompatibel 100% hijau.

### B. Berkas Baru yang Dibuat
1. **Migrasi & Model (`Database/Migrations/` & `Models/`):**
   - `backend/app/Database/Migrations/2026-12-06-000009_CreateRegionCacheTable.php`
   - `backend/app/Database/Migrations/2026-12-06-000010_CreateUserAddressesTable.php`
   - `backend/app/Models/RegionCacheModel.php`
   - `backend/app/Models/UserAddressModel.php`
2. **Validasi & Trait (`Traits/` & `Validation/`):**
   - `backend/app/Traits/JsonRequestValidationTrait.php`
   - `backend/app/Traits/ApiControllerSecurityTrait.php` *(berisi `requireAuthenticatedUser()` & `applyNoStoreHeaders()`, dipakai bersama `AuthController`, `ProfileController`, `AddressController`)*
   - `backend/app/Validation/ProfileValidationRules.php`
   - `backend/app/Validation/AddressValidationRules.php`
   - `backend/app/Validation/RegionQueryValidationRules.php`
3. **DTO / Serializer (`DTO/`):**
   - `backend/app/DTO/RegionItemDto.php` *(eksplisit `id: int` dari `region_cache.region_id`, `name: string`)*
   - `backend/app/DTO/UserAddressDto.php` *(konversi ketat dari MySQLi `numberNative = false`: `int`, `bool`, `?string`, ISO-8601 `DATE_ATOM` untuk timestamps, tanpa `user_id`)*
3. **Gateway & Service Layer (`Services/`):**
   - `backend/app/Services/Region/RegionGatewayInterface.php`
   - `backend/app/Services/Region/RajaOngkirRegionGateway.php`
   - `backend/app/Services/Region/RegionGatewayException.php`
   - `backend/app/Services/Region/RegionService.php`
   - `backend/app/Services/ProfileService.php`
   - `backend/app/Services/AddressService.php`
   - `backend/app/Services/StoreHelpService.php`
4. **Controllers V1 (`Controllers/Api/V1/`):**
   - `backend/app/Controllers/Api/V1/ProfileController.php`
   - `backend/app/Controllers/Api/V1/RegionController.php`
   - `backend/app/Controllers/Api/V1/AddressController.php`
   - `backend/app/Controllers/Api/V1/StoreHelpController.php`
5. **Pengujian PHPUnit & Support (`tests/`):**
   - `backend/tests/_support/FakeRegionGateway.php`
   - `backend/tests/unit/RegionServiceTest.php`
   - `backend/tests/unit/StoreHelpServiceTest.php`
   - `backend/tests/feature/ProfileEndpointTest.php`
   - `backend/tests/feature/RegionEndpointTest.php`
   - `backend/tests/feature/AddressEndpointTest.php`
   - `backend/tests/feature/StoreHelpEndpointTest.php`

---

## 3. Rencana Implementasi *Bottom-Up*

### Lapisan 0 — Kontrak Bisnis & API (*Contract-First* di `docs/api/openapi.json`)
Tambahkan tag baru (`Profile`, `Regions`, `Addresses`, `Store`) dan skema sesuai amplop [`ApiResponseTrait.php`](file:///D:/flutter/toko-bunga/backend/app/Traits/ApiResponseTrait.php) & header keamanan [`AuthController.php`](file:///D:/flutter/toko-bunga/backend/app/Controllers/Api/V1/AuthController.php#L185-L191):
- **Header Keamanan:** Seluruh endpoint `/api/v1/profile` dan `/api/v1/addresses*` mengembalikan `Cache-Control: no-store` dan `Pragma: no-cache`.
- **Respons `links.self`:** Setiap operasi mengembalikan `links: { self: "<canonical-path>" }`.
- **Daftar Endpoint & Status Code Resmi:**
  1. `GET /api/v1/profile` (`bearerAuth` — semua role: `customer`, `staff`, `owner`) ➔ `200` (`UserProfile`), `401`, `429`.
  2. `PUT /api/v1/profile` (`bearerAuth` — semua role: `customer`, `staff`, `owner`) ➔ `UpdateProfileRequest` (`name` wajib 2–120 char; `phone` opsional/nullable max 20 char — jika key `phone` absen dari JSON, pertahankan nilai lama; jika `null`/`""`, kosongkan menjadi `null`) ➔ `200` (`UserProfile`), `400`, `401`, `422`, `429`.
  3. `GET /api/v1/regions/provinces` (`bearerAuth`) ➔ `200` (`RegionItem[]`), `401`, `429`, `503`.
  4. `GET /api/v1/regions/cities?province_id={id}` (`bearerAuth`) ➔ `200` (`RegionItem[]`), `401`, `422` (`province_id` non-integer / tidak eksis di daftar provinsi), `429`, `503`.
  5. `GET /api/v1/regions/subdistricts?city_id={id}&province_id={pid}` (`bearerAuth`; `province_id` opsional) ➔ `200` (`RegionItem[]`), `401`, `422` (`city_id` / `province_id` non-integer atau tidak valid; bila `city_id` belum ter-cache dan `province_id` valid diberikan, server otomatis mengisi cache kota induk lewat `getCities($provinceId)` sebelum memvalidasi `city_id`), `429`, `503`.
  6. `GET /api/v1/addresses` (`bearerAuth`, `Customer` only) ➔ `200` *Flat List* `UserAddress[]` (maks 10 item, urut `is_default DESC, updated_at DESC, id DESC`), `401`, `403`, `429`.
  7. `POST /api/v1/addresses` (`bearerAuth`, `Customer` only) ➔ `CreateAddressRequest` ➔ `201` (`UserAddress`), `400`, `401`, `403`, `422` (validasi field, batas maksimal 10 alamat tercapai, atau hierarki wilayah tidak valid), `429`, `503` (bila wilayah belum ter-cache dan RajaOngkir gagal tanpa stale cache).
  8. `GET /api/v1/addresses/{id}` (`bearerAuth`, `Customer` only) ➔ `200` (`UserAddress`), `401`, `403`, `404` (`NOT_FOUND` seragam anti-enumeration), `429`.
  9. `PUT /api/v1/addresses/{id}` (`bearerAuth`, `Customer` only) ➔ `UpdateAddressRequest` ➔ `200` (`UserAddress`), `400`, `401`, `403`, `404`, `422` (termasuk bila alamat sedang utama dan dikirim `is_default: false`), `429`, `503`.
  10. `DELETE /api/v1/addresses/{id}` (`bearerAuth`, `Customer` only) ➔ `200` (`data: null`), `401`, `403`, `404`, `429`.
  11. `PATCH /api/v1/addresses/{id}/default` (`bearerAuth`, `Customer` only) ➔ `200` (`UserAddress`), `401`, `403`, `404`, `429`.
  12. `GET /api/v1/store/help` (`Public`) ➔ `200` (`StoreHelpData`: `store_name`, `whatsapp_number`, `whatsapp_url`, `store_address`), `429`, `503`.

- **Kontrak Serialisasi DTO Ketat (`numberNative = false` pada MySQLi):**
  - `RegionItem`: `{ id: int (dari region_cache.region_id, BUKAN PK id), name: string }`
  - `UserAddress`: `{ id: int, label: ?string, recipient_name: string, recipient_phone: string, province_id: int, province_name: string, city_id: int, city_name: string, subdistrict_id: int, subdistrict_name: string, postal_code: ?string, full_address: string, handling_notes: ?string, is_default: bool, created_at: string (DATE_ATOM), updated_at: string (DATE_ATOM) }` *(tanpa field internal `user_id`)*.
  - `StoreHelpData`: `{ store_name: string, whatsapp_number: string, whatsapp_url: string, store_address: string }`.

### Lapisan 1 — Fondasi Data & Skema MySQL (`Migrations` & `Models`)
1. **`2026-12-06-000009_CreateRegionCacheTable`:**
   - Kolom: `id` (`BIGINT UNSIGNED PK AI`), `region_type` (`ENUM('province','city','subdistrict')`), `region_id` (`INT UNSIGNED`), `parent_id` (`INT UNSIGNED NULL`), `name` (`VARCHAR(150)`), `cached_at` (`DATETIME NOT NULL`), `created_at` (`DATETIME NOT NULL`), `updated_at` (`DATETIME NOT NULL`).
   - Keys: `UNIQUE KEY uq_region_cache_type_id (region_type, region_id)`, `KEY idx_region_cache_type_parent (region_type, parent_id)`.
2. **`2026-12-06-000010_CreateUserAddressesTable`:**
   - Kolom: `id` (`BIGINT UNSIGNED PK AI`), `user_id` (`BIGINT UNSIGNED`), `label` (`VARCHAR(60) NULL`), `recipient_name` (`VARCHAR(120)`), `recipient_phone` (`VARCHAR(20)`), `province_id` (`INT UNSIGNED`), `province_name` (`VARCHAR(150)`), `city_id` (`INT UNSIGNED`), `city_name` (`VARCHAR(150)`), `subdistrict_id` (`INT UNSIGNED`), `subdistrict_name` (`VARCHAR(150)`), `postal_code` (`VARCHAR(10) NULL`), `full_address` (`TEXT`), `handling_notes` (`VARCHAR(255) NULL`), `is_default` (`TINYINT(1) UNSIGNED DEFAULT 0`), `created_at` (`DATETIME NOT NULL`), `updated_at` (`DATETIME NOT NULL`).
   - Keys & FK: `KEY idx_user_addresses_user_default_updated (user_id, is_default, updated_at)`, `FOREIGN KEY fk_user_addresses_user (user_id) REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE`.
3. **`RegionCacheModel` & `UserAddressModel`:** `$useSoftDeletes = false`, `$protectFields = true`, `$allowedFields` ketat hanya kolom sah.

### Lapisan 2 — Logika Domain & Integrasi (`Services/`)
1. **`RegionGatewayInterface`, `RegionGatewayException`, & `RajaOngkirRegionGateway`:**
   - Kontrak RajaOngkir Komerce V2 (`RAJAONGKIR_BASE_URL = https://rajaongkir.komerce.id/api/v1`, header `Key: <RAJAONGKIR_API_KEY>`):
     * `fetchProvinces()` ➔ `GET /destination/province` (`data: [{ id, name }]`)
     * `fetchCities(int $provinceId)` ➔ `GET /destination/city/{province_id}` (`data: [{ id, name }]`, `parent_id = $provinceId`)
     * `fetchSubdistricts(int $cityId)` ➔ `GET /destination/district/{city_id}` (`data: [{ id, name }]`, `parent_id = $cityId`)
   - Menggunakan `Services::curlrequest(['http_errors' => false, 'timeout' => 10, 'connect_timeout' => 5], false)` dengan fallback `RAJAONGKIR_BASE_URL` default `https://rajaongkir.komerce.id/api/v1` dan membungkus seluruh `$client->get(...)` di dalam `try ... catch (Throwable)` agar exception jaringan melempar `RegionGatewayException`.
   - Deteksi **fail-fast** bila `RAJAONGKIR_API_KEY` kosong atau bernilai placeholder `'REPLACE_ME_KOMERCE_API_KEY'`.
   - **Sanitasi Error & Log:** `RegionGatewayException` & `log_message` dilarang pernah menyertakan API key maupun body mentah eksternal ke respons JSON klien.
2. **`RegionService`:**
   - TTL cache: `2592000` detik (30 hari).
   - **Anti-*Cache Penetration* (Wajib sebelum hit Gateway):**
     * `getCities(int $provinceId)`: panggil `findRegionById('province', $provinceId)` (atau fetch daftar provinsi lewat `getProvinces()` jika belum ada cache provinsi). Jika `$provinceId` tidak ditemukan di daftar provinsi resmi, lempar `ApiDomainException('VALIDATION_ERROR', ..., 422, ['province_id' => '...'])` **tanpa memanggil `fetchCities`**.
     * `getSubdistricts(int $cityId, ?int $provinceId = null)`: cek `findRegionById('city', $cityId)` pada `region_cache` tipe `'city'`. Jika belum ada dan `$provinceId !== null`, panggil `getCities($provinceId)` terlebih dahulu untuk *cold-cache self-healing* lalu cek ulang `findRegionById('city', $cityId)`. Jika tetap tidak ditemukan, lempar `ApiDomainException('VALIDATION_ERROR', ..., 422, ['city_id' => '...'])` **tanpa memanggil `fetchSubdistricts`**.
   - **Concurrency Lock (`flock` OS) & Lifecycle Aman:**
     * Pastikan direktori `WRITEPATH . 'cache'` dibuat bila belum ada (`is_dir` + `mkdir`), buka lock file `region_{$type}_{$parentId}.lock`, akuisisi `flock($fp, LOCK_EX)` sebelum *double-checked locking* DB, dan wajib lepas `flock($fp, LOCK_UN)` + `fclose($fp)` di dalam blok `finally`.
   - **Query `parent_id = NULL` & Anti-Stampede:**
     * Saat `parent_id === null` (`province`), selalu gunakan Query Builder `$builder->where('parent_id', null)` (menghasilkan `IS NULL`, bukan `= NULL`).
     * Saat hasil gateway tidak kosong, lakukan dalam transaksi DB (`transBegin/commit/rollback`): hapus baris anak stale pada scope `(region_type, parent_id)` yang tidak ada lagi atau replace seragam dengan `cached_at` seragam agar `MIN(cached_at)` tidak pernah memicu *cache stampede*.
   - **Stale-If-Error Fallback:** Jika gateway melempar `RegionGatewayException` namun data lama eksis di `region_cache`, kembalikan data *stale* sambil `log_message('warning', ...)` tanpa menyebut secret; jika cache benar-benar kosong, lempar `ApiDomainException('SERVICE_UNAVAILABLE', 'Layanan data wilayah sementara tidak tersedia.', 503)`.
   - **`verifyHierarchy(int $provinceId, int $cityId, int $subdistrictId)`:** Memastikan `province` eksis (`getProvinces`), `city` eksis di bawah `provinceId` (`getCities($provinceId)`), dan `subdistrict` eksis di bawah `cityId` (`getSubdistricts($cityId, $provinceId)`). Mengembalikan `['province_name' => ..., 'city_name' => ..., 'subdistrict_name' => ...]`, atau `422 VALIDATION_ERROR` bila kombinasi wilayah tidak valid.
3. **`ProfileService`:**
   - Memproyeksikan kolom aman eksplisit (`id, name, email, phone, role, is_active, created_at`) tanpa `password_hash`/`token_version`.
   - `updateProfile(AuthenticatedUser $user, array $payload)`: perbarui `name`; pada `phone`, **hanya** mutasi kolom `phone` jika `array_key_exists('phone', $payload)` (ubah `""` atau `null` menjadi `null`; bila key `phone` tidak dikirim di body JSON, pertahankan nomor lama). `email` & `role` tidak pernah disentuh.
4. **`AddressService`:**
   - `MAX_ADDRESSES_PER_USER = 10`.
   - **Whitelist Field Eksplisit:** Susun array `$sanitizedData` per kolom secara manual sebelum ke `UserAddressModel` (pantang meneruskan `$payload` mentah).
   - **`listForUser(int $userId)`:** `WHERE user_id = $userId ORDER BY is_default DESC, updated_at DESC, id DESC`, dipetakan via `UserAddressDto`.
   - **`findForUser(int $userId, int $addressId)`:** `WHERE id = $addressId AND user_id = $userId` ➔ `404 NOT_FOUND` seragam (anti-enumeration).
   - **Pemisahan Ketat I/O Eksternal dari Lock Transaksi (`C1`):**
     * `create`: (a) lakukan *early read* cek jumlah alamat `< 10` (tolak `422` cepat sebelum memukul gateway), (b) panggil `RegionService::verifyHierarchy()` **di luar transaksi & lock DB**, (c) barulah buka `transBegin` + `SELECT id FROM users WHERE id = ? FOR UPDATE` ➔ hitung ulang total alamat (`>= 10` tolak `422`) ➔ jika `count === 0` atau `is_default === true`, reset semua milik user ke `0` dan insert dengan `is_default = 1`, lalu `transCommit`.
     * `update`: (a) lakukan *early read* kepemilikan (`404` jika tidak ada) & cek aturan `is_default === false` pada alamat utama (`422`), (b) panggil `RegionService::verifyHierarchy()` **di luar transaksi & lock DB**, (c) buka `transBegin` + `SELECT id FROM users WHERE id = ? FOR UPDATE` ➔ verifikasi ulang kepemilikan (`404`) & aturan `is_default === false` (`422`) ➔ jika key `is_default` tidak dikirim di `$payload`, pertahankan nilai `is_default` lama di DB; jika `is_default === true`, reset semua milik user ke `0` dan set target ke `1`, lalu `transCommit`.
     * `setDefault`: `transBegin` + `SELECT id FROM users WHERE id = ? FOR UPDATE` ➔ cek kepemilikan (`404`) ➔ reset semua milik user ke `0` ➔ set target ke `1` ➔ `transCommit`.
     * `delete`: `transBegin` + `SELECT id FROM users WHERE id = ? FOR UPDATE` ➔ cek kepemilikan (`404`) ➔ *Hard Delete* target ➔ jika `wasDefault === true`, cari 1 alamat tersisa (`ORDER BY updated_at DESC, id DESC LIMIT 1`) dan set `is_default = 1` ➔ `transCommit`.
5. **`StoreHelpService`:**
   - Ambil baris `id = 1` dari `StoreSettingModel`; jika tidak ada lempar `503 SERVICE_UNAVAILABLE`.
   - Sanitasi nomor WA: ambil digit saja (`preg_replace('/\D+/', '', $raw)`). Jika diawali `0`, ganti awalan `0` -> `62`; jika diawali `8`, tambahkan awalan `62`. Jika panjang digit ternormalisasi `< 8` atau kosong, lempar `503 SERVICE_UNAVAILABLE`. Susun `whatsapp_url = "https://wa.me/{$normalized}"` dan kembalikan hanya `store_name`, `whatsapp_number` (ternormalisasi), `whatsapp_url`, `store_address`.

### Lapisan 3 — Gerbang Keamanan & HTTP API (`Traits/`, `Validation/`, `Controllers/`, `Routes.php`)
1. **`JsonRequestValidationTrait` & `ApiControllerSecurityTrait`:**
   - Parsing body JSON menggunakan `$this->request->getJSON(false)` untuk memastikan body adalah objek JSON (`\stdClass`) dan menolak `[]` maupun JSON rusak dengan `400 BAD_REQUEST`.
   - **Guard Tipe Primitif Ketat (Anti-Bypass `permit_empty` & Anti-*Type Juggling*):**
     * `trimStringFields`: tolak `422` bila value bukan `string`, lalu `trim()`.
     * `rawStringFields` *(untuk `password`, `current_password`, `new_password`, `refresh_token` — mempertahankan spasi sah)*: tolak `422` bila value bukan `string`, tanpa `trim()`.
     * `nullableStringFields`: izinkan `null` atau `string`; tolak `422` untuk `[]`, `bool`, `int`, `object`; `trim()` string lalu normalisasi `""` menjadi `null` agar field opsional tidak gagal oleh `regex_match`.
     * `intFields`: tolak `422` bila value bukan `int` asli JSON (`is_int($val)` — tolak `"12"`, `12.5`, `true`, `[]`).
     * `boolFields`: tolak `422` bila value bukan `bool` asli JSON (`is_bool($val)` — mencegah jebakan PHP `(bool) "false" === true`; pengiriman `is_default: null` tetap ditolak `422`).
   - Ekstrak `requireAuthenticatedUser()` dan `applyNoStoreHeaders()` ke `ApiControllerSecurityTrait` untuk dipakai bersama `AuthController`, `ProfileController`, dan `AddressController` (menjaga 100% kompatibilitas tes `E1-S2a`).
2. **Rules Validasi:**
   - **`ProfileValidationRules::update()`:**
     * `name`: `['required', 'string', 'min_length[2]', 'max_length[120]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]']`
     * `phone`: `['permit_empty', 'string', 'min_length[8]', 'max_length[20]', 'regex_match[/^(?=.*\d{8,})\+?[0-9\s\-()]{8,20}$/]']` *(hanya dievaluasi jika non-null setelah trim & normalisasi; `""` atau `null` diset ke `null`; mencegah string tanpa digit seperti `"--------"`)*.
   - **`RegionQueryValidationRules`:** Validasi query parameter `province_id` / `city_id` wajib scalar string/numeric bilangan bulat positif (`! is_array($raw) && preg_match('/^[1-9]\d*$/', trim((string) $raw)) === 1`), tolak `422` bila tidak valid.
   - **`AddressValidationRules::upsert()`:**
     * `label`: `['permit_empty', 'string', 'max_length[60]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]']` *(opsional nullable, `""` dinormalisasi ke `null`)*
     * `recipient_name`: wajib `min_length[2]`, `max_length[120]` + regex anti-CRLF
     * `recipient_phone`: wajib `min_length[8]`, `max_length[20]`, `regex_match[/^(?=.*\d{8,})\+?[0-9\s\-()]{8,20}$/]`
     * `province_id`, `city_id`, `subdistrict_id`: wajib integer `>= 1` (`is_natural_no_zero`)
     * `postal_code`: `['permit_empty', 'string', 'regex_match[/^\d{5}$/]']` *(opsional nullable, `""` dinormalisasi ke `null`)*
     * `full_address`: wajib `min_length[5]`, `max_length[1000]` + larangan karakter kontrol berbahaya `'/^[^\x00-\x08\x0B\x0C\x0E-\x1F\x7F]+$/u'`
     * `handling_notes`: `['permit_empty', 'string', 'max_length[255]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]']` *(opsional nullable, `""` dinormalisasi ke `null`)*
     * `is_default`: opsional boolean asli JSON (bila absen saat `PUT`, pertahankan nilai lama; bila `null`, tolak `422`)
3. **`Routes.php` & Filter Order (`Filters.php` note):**
   - Karena `ratelimit` sudah berada di `Filters::$required` (`60/60` global `api_v1`), rute `/api/v1/regions/*` dan `/api/v1/profile` cukup memakai `['filter' => 'auth']` (tidak menumpuk 2 bucket secara ganda).
   - Rute `/api/v1/addresses` dan `/api/v1/addresses/(:num)` memakai sintaks array eksplisit **`['filter' => ['auth', 'role:customer', 'ratelimit:30,60,addresses_api']]`** agar `AuthFilter` selalu berjalan lebih dulu sebelum `RoleFilter`, serta batas mutasi/baca alamat lebih ketat (30/menit).
   - Rute `GET api/v1/store/help` bersifat publik (tanpa `auth`).

---

## 4. Rencana Verifikasi & *Strict TDD* (Jaring Pengaman)
1. **Fase Red (Sebelum Kode Produksi):** Tulis unit tests (`RegionServiceTest`, `StoreHelpServiceTest`) dan feature/DB tests (`ProfileEndpointTest`, `RegionEndpointTest`, `AddressEndpointTest`, `StoreHelpEndpointTest`) dengan `FakeRegionGateway` sehingga gagal lebih dulu (*Red*).
2. **Fase Green & Refactor:** Implementasikan lapisan 0–3 *Bottom-Up*, jalankan:
   - `php -l` pada seluruh file PHP baru/terubah (`0` error).
   - `composer test` (seluruh suite PHPUnit lama + baru 100% pass tanpa skip).
3. **Skenario Uji Wajib Tercakup:**
   - `PUT /profile`: update sukses `name`/`phone`, `phone` dipertahankan saat key absen vs di-set `null`, `email`/`role` diabaikan, `422` pada karakter kontrol / `phone: []`, terbuka untuk `Customer`/`Staff`/`Owner`.
   - `GET /regions/*`: *cache miss -> hit* (gateway terpanggil tepat 1x), *stale-if-error* saat gateway gagal, `503` saat cache kosong, `422` anti-*cache penetration* saat `province_id`/`city_id` fiktif atau non-integer tanpa memukul gateway.
   - `/addresses*`: `403` untuk `Staff`/`Owner`, `404` anti-IDOR lintas user, *hard limit* alamat ke-11 ditolak `422`, `PUT` alamat utama dengan `is_default: false` ditolak `422`, hapus alamat utama otomatis mempromosikan alamat tersisa terbaru menjadi utama dalam transaksi `FOR UPDATE`, dan `422` hierarki wilayah tak cocok / boolean `"false"` palsu.
   - `GET /store/help`: `200` untuk `Guest`, normalisasi `whatsapp_url`, dan `503` bila setting nomor WA rusak/kosong.
