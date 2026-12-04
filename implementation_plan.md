# [TECH SPEC] [FEAT] Issue #3: Backend Autentikasi JWT, Rotasi Refresh Token, Lupa Sandi OTP, RBAC Filters, & Kontrak OpenAPI (E1-S2a)

- **Target GitHub Issue:** [#3](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/3)
- **Branch Terkait:** `feature/issue-3-backend-auth-jwt-rbac`
- **Traceability (`PRD.md`):** `[Covers: FR-2, FR-3, FR-4, RULE-10, RULE-11]`
- **Prasasti Epik:** `docs/epics/e1-s2-auth-navigation.md` (`E1-S2a` — Fase 1 dari 2)
- **ADR & Konsensus Terkait:** `[ADR-2026-12-03]` (`.agents/rules/ARCHITECTURE.md`) + Konsensus `/design-review #3` (`1A`, `2B`, `3A`, `4A`, `5A`) + Revisi Adversarial Review (`A2`, `B2`, & 9 *Batch Fixes*)
- **Status Tech Spec:** **Final & Siap `/tdd`** *(Lulus Adversarial Plan Review 3-Lensa)*
- **Arsip Permanen:** `docs/specs/issue-03-feat-backend-auth-jwt-rbac.md`

---

## 1. Ringkasan Tujuan & Batas Ruang Lingkup
Membangun fondasi autentikasi dan otorisasi **Backend REST API CodeIgniter 4** untuk **Tunas Mekar Jaya** mencakup:
1. **8 Endpoint `/api/v1/auth/*`:** `register`, `login`, `refresh`, `forgot-password`, `reset-password`, `me`, `logout`, dan `password`.
2. **Middleware RBAC Reusable (`AuthFilter`, `RoleFilter`) & `AuthContext`:** Siap dipakai ulang oleh seluruh endpoint Epik 1–3 (`Guest`, `Customer`, `Staff`, `Owner`) dengan cek real-time `is_active = 1` **dan** `token_version` (`B2` — pencabutan instan Access Token lama dengan 0 query DB tambahan).
3. **Pengiriman OTP Modular (`OtpMailerInterface`):** `SmtpOtpMailer` (default `production`, *fail-loud `503`* + *compensating delete* jika SMTP gagal — `A2`) & `LogOtpMailer` (khusus `development`/`testing`, *fail-closed* di `production`).
4. **Kontrak API Tunggal (`docs/api/openapi.json`):** Mengunci skema request/response, header keamanan (`Cache-Control: no-store`), & kode error granular untuk tim Mobile Flutter (`E1-S2b`).

**Batas Tegas (*Out of Scope*):**
- **0 perubahan di direktori `mobile/`** (seluruh UI & Dio interceptor Flutter masuk ke sub-tiket `E1-S2b`).
- **0 kebocoran *Non-Goals* `PRD.md`:** Tidak ada registrasi `Staff`/`Owner` publik, tidak ada OTP di respons JSON, dan tidak ada HTML View.

---

## 2. Peta Berkas Terdampak (*Blast Radius*)

### A. Berkas Eksisting yang Dimodifikasi *(Waspada Regresi)*
| Berkas | Perubahan Utama | Risiko Regresi yang Dijaga |
| :--- | :--- | :--- |
| `backend/composer.json` (+ `composer.lock`) | Menambah `firebase/php-jwt` (kompatibel PHP 8.2–8.5) | Autoload PSR-4 & PHPUnit `E1-S1` tetap 100% hijau |
| `backend/.env.example` | Menambah konfigurasi `MAIL_DRIVER`, `SMTP_*`, `MAIL_FROM_*`, `OTP_TTL_MINUTES`, `OTP_MAX_ATTEMPTS`, `OTP_COOLDOWN_SECONDS`, `AUTH_LOGIN_MAX_ATTEMPTS`, `AUTH_LOGIN_DECAY_SECONDS` | Tidak menimpa variabel `JWT_*`, `MIDTRANS_*`, `RAJAONGKIR_*`, `SEED_*`, `CORS_*` |
| `backend/app/Config/Email.php` | Menghubungkan konstruktor ke env `SMTP_*` & `MAIL_FROM_*` (dengan guard `SMTP_PORT > 0 ? $port : 587`) | Default tetap aman jika env kosong |
| `backend/app/Config/Filters.php` | Mendaftarkan alias `'auth' => AuthFilter::class` dan `'role' => RoleFilter::class` | `$required` (`apicors`, `ratelimit`) tetap utuh untuk `GET /api/v1/health` & 404 |
| `backend/app/Config/Routes.php` | Menambahkan grup `auth` (8 endpoint `/api/v1/auth/*` + filter `ratelimit` per rute & `auth`) | `GET /api/v1/health`, `OPTIONS`, & `set404Override` JSON tetap identik |
| `backend/app/Config/Services.php` | Mendaftarkan factory `authContext`, `jwtService`, `otpMailer`, `authService`, `passwordResetService` | Mendukung `Services::resetSingle(...)` di pengujian PHPUnit |
| `backend/app/Models/UserModel.php` | Menambah `'token_version'` ke `$allowedFields` (`B2`) | `UserSeeder` & `CoreMigrationSeederTest` tetap 100% hijau |
| `backend/app/Filters/RateLimitFilter.php` | Multi-bucket `WeakMap` (`2B`) + hapus `unset` di `after()` + lindungi header `429` (`Services::response(null, false)`) agar tidak tertimpa menjadi `60/60` | `HealthEndpointTest` (limit 60, IPv6 `::1`, 429 + `Retry-After`) tetap 100% lolos |
| `backend/app/Exceptions/ApiExceptionHandler.php` | Menambah pemetaan `ApiDomainException` (`401`/`403`/`422`/`429`/`503` + `errors` + penerusan `$exception->getHeaders()`) sebagai jaring pengaman lapis kedua | `ErrorHandlingTest` (masking 500, 503, 404, 405, 422, CORS) tetap 100% lolos |
| `docs/api/openapi.json` | Menambah tag `Auth`, 8 path `/api/v1/auth/*`, header `Cache-Control: no-store`, serta schema DTO & error granular | Path `/api/v1/health` & komponen eksisting tetap valid OpenAPI 3.0.3 |
| `docs/epics/e1-s2-auth-navigation.md` | Menambah catatan kontrak `4A` (`PUT /auth/password` menerbitkan pasangan token baru untuk `E1-S2b`) | Tetap patuh skema resmi `project-epic-persistence` |

### B. Berkas Baru yang Dibuat
- **Migrasi & Model:**
  - `backend/app/Database/Migrations/2026-12-04-000007_CreatePasswordResetTokensTable.php`
  - `backend/app/Database/Migrations/2026-12-04-000008_AddTokenVersionToUsersTable.php` *(Keputusan `B2`)*
  - `backend/app/Models/PasswordResetTokenModel.php`
- **DTO, Validation Rules, & Exception Domain:**
  - `backend/app/DTO/AuthenticatedUser.php`
  - `backend/app/Validation/AuthValidationRules.php` *(menjaga `AuthController` tetap tipis $\le 20$ baris/aksi)*
  - `backend/app/Exceptions/ApiDomainException.php` *(implements `CodeIgniter\HTTP\ResponsableInterface`)*
- **Services & Mailer Adapters:**
  - `backend/app/Services/AuthContext.php`
  - `backend/app/Services/JwtService.php`
  - `backend/app/Services/AuthService.php`
  - `backend/app/Services/PasswordResetService.php`
  - `backend/app/Services/Mail/OtpMailerInterface.php`
  - `backend/app/Services/Mail/SmtpOtpMailer.php`
  - `backend/app/Services/Mail/LogOtpMailer.php`
- **Filters & Controller:**
  - `backend/app/Filters/AuthFilter.php`
  - `backend/app/Filters/RoleFilter.php`
  - `backend/app/Controllers/Api/V1/AuthController.php`
- **Automated Tests (Strict TDD PHPUnit):**
  - `backend/tests/unit/JwtServiceTest.php`
  - `backend/tests/unit/OtpMailerTest.php`
  - `backend/tests/feature/AuthFlowTest.php`
  - `backend/tests/feature/PasswordResetTest.php`
  - `backend/tests/feature/RbacFilterTest.php`
  - *(Update)* `backend/tests/feature/ErrorHandlingTest.php` & `backend/tests/feature/HealthEndpointTest.php`

---

## 3. Desain Database & Diagram Relasi (`database_design_checklist.md`)

```mermaid
erDiagram
    users ||--o{ refresh_tokens : "memiliki sesi"
    users ||--o{ password_reset_tokens : "meminta OTP reset"

    users {
        BIGINT id PK
        VARCHAR_120 name
        VARCHAR_191 email UK
        VARCHAR_20 phone "NULL"
        VARCHAR_255 password_hash
        ENUM role "customer|staff|owner"
        TINYINT_1 is_active "DEFAULT 1"
        INT_UNSIGNED token_version "DEFAULT 1 (B2)"
        DATETIME created_at
        DATETIME updated_at
    }

    refresh_tokens {
        BIGINT id PK
        BIGINT user_id FK
        CHAR_64 token_hash UK
        DATETIME expires_at
        DATETIME revoked_at "NULL"
        DATETIME created_at
    }

    password_reset_tokens {
        BIGINT id PK
        BIGINT user_id FK
        CHAR_64 otp_hash
        TINYINT_UNSIGNED attempts "DEFAULT 0"
        DATETIME expires_at
        DATETIME used_at "NULL"
        DATETIME created_at
    }
```

### Checklist Fondasi Database (Tingkat 1)
1. **Normalisasi & Pemisahan Entitas:** `password_reset_tokens` terpisah dari `users` & `refresh_tokens`; penambahan `users.token_version` (`B2`) menjaga 0 query tambahan saat validasi revokasi instan di `AuthFilter`.
2. **Integritas Referensial (`ON DELETE` Eksplisit):** `fk_password_reset_tokens_user` pada `user_id` ➔ `users(id)` menggunakan `ON DELETE CASCADE` & `ON UPDATE CASCADE` (selaras `refresh_tokens`).
3. **Engine, Tipe Data Presisi, & Jam Tunggal Anti-Skew:** InnoDB (wajib untuk *row-level locking* `SELECT ... FOR UPDATE`), `otp_hash CHAR(64)`, `attempts TINYINT UNSIGNED DEFAULT 0`, `token_version INT UNSIGNED NOT NULL DEFAULT 1`. **Larangan SQL `NOW()`:** seluruh kolom `DATETIME` (`expires_at`, `revoked_at`, `used_at`, `created_at`, `updated_at`) wajib ditulis dari jam PHP tunggal (`$nowTs = time(); date('Y-m-d H:i:s', $nowTs)`) via *bound parameter* `?` agar 100% kebal timezone skew (`Asia/Jakarta` vs MySQL UTC).
4. **Strategi Indexing Anti Full-Table Scan:**
   - `PRIMARY KEY (id)`
   - `INDEX idx_password_reset_tokens_user_expires (user_id, expires_at)` — lookup token aktif & pembersihan token kedaluwarsa.
   - `INDEX idx_password_reset_tokens_user_created (user_id, created_at)` — cek *cooldown* 60 detik (`5A`) pada `forgot-password`.
5. **Integritas Konkurensi & Anti-Deadlock:**
   - Transaksi manual wajib memanggil `$db->resetTransStatus()` sebelum `$db->transBegin()`, memverifikasi hasil tiap write + `$db->transStatus() !== false` sebelum `$db->transCommit()` (melindungi mode `production` saat `DBDebug = false`), dan melakukan rollback pada `catch (Throwable)` jika `$db->transDepth > 0`.
   - Di `AuthService::refresh()`, baca `users` menggunakan `SELECT` biasa (tanpa `FOR SHARE`) untuk memutus siklus deadlock `refresh_tokens -> users` vs `users -> refresh_tokens`.
   - Di `PasswordResetService::forgotPassword()`, kunci baris `SELECT id FROM users WHERE id = ? FOR UPDATE` di dalam transaksi sebelum mengecek cooldown dan menyisipkan OTP baru (mencegah race condition double-submit).

---

## 4. Rencana Implementasi *Bottom-Up*

### Lapisan 0 — Kontrak Bisnis, OpenAPI, & Dependensi
1. **Kontrak Payload & OpenAPI (`docs/api/openapi.json`):**
   - Tambahkan tag `Auth` dan 8 path `/api/v1/auth/*` dengan header **`Cache-Control: no-store`** + **`Pragma: no-cache`** pada respons token & `/me`:
     - `POST /api/v1/auth/register` (`201`, `400`, `422`, `429`) — `security: []`, `data`: `{ user, access_token, refresh_token, token_type: "Bearer", expires_in }`
     - `POST /api/v1/auth/login` (`200`, `400`, `401`, `422`, `429`) — `security: []`, `data`: `{ user, access_token, refresh_token, token_type: "Bearer", expires_in }`
     - `POST /api/v1/auth/refresh` (`200`, `400`, `401`, `422`, `429`) — `security: []`, `data`: `{ user, access_token, refresh_token, token_type: "Bearer", expires_in }`
     - `POST /api/v1/auth/forgot-password` (`200`, `400`, `422`, `429`, `503`) — `security: []`, `data: null` *(503 saat SMTP gagal — `A2`)*
     - `POST /api/v1/auth/reset-password` (`200`, `400`, `422`, `429`) — `security: []`, `data: null`
     - `GET /api/v1/auth/me` (`200`, `401`, `429`) — `security: [{ bearerAuth: [] }]`, `data`: `UserProfile` (`{ id, name, email, phone, role, is_active, created_at }` dengan `is_active: bool` dan `created_at` berformat ISO-8601 `DATE_ATOM` selaras `HealthService.php:61`; `token_version` & `password_hash` tidak pernah diekspos)
     - `POST /api/v1/auth/logout` (`200`, `400`, `401`, `422`, `429`) — `security: [{ bearerAuth: [] }]`, `data: null`
     - `PUT /api/v1/auth/password` (`200`, `400`, `401`, `422`, `429`) — `security: [{ bearerAuth: [] }]`, `data`: `{ access_token, refresh_token, token_type: "Bearer", expires_in }` (`4A`)
   - Kunci daftar kode error standar:
     - `400`: `BAD_REQUEST` (malformed JSON / body non-object)
     - `401`: `UNAUTHORIZED`, `TOKEN_EXPIRED`, `TOKEN_INVALID`, `INVALID_CREDENTIALS`, `ACCOUNT_INACTIVE`, `REFRESH_TOKEN_INVALID`, `REFRESH_TOKEN_REUSED`
     - `403`: `FORBIDDEN`
     - `422`: `VALIDATION_ERROR` (dengan objek `errors` per-field — termasuk salah `current_password` & OTP salah/kedaluwarsa)
     - `429`: `RATE_LIMIT_EXCEEDED` (dengan header `Retry-After`)
     - `503`: `SERVICE_UNAVAILABLE` (kegagalan koneksi SMTP saat `forgot-password` — `A2`)
2. **Sinkronisasi Prasasti Epik (`docs/epics/e1-s2-auth-navigation.md`):**
   - Catat kontrak `4A` (`PUT /auth/password` mengembalikan pasangan token baru) dan format `UserProfile` agar sesi `E1-S2b` langsung sinkron.
3. **Dependensi & Konfigurasi Env (`backend/composer.json`, `backend/.env.example`, `backend/app/Config/Email.php`):**
   - Pasang `firebase/php-jwt` via `composer require firebase/php-jwt`.
   - Tambahkan template env SMTP, OTP, dan login throttle ke `backend/.env.example`: `MAIL_DRIVER=smtp`, `SMTP_HOST`, `SMTP_PORT=587`, `SMTP_USER`, `SMTP_PASS`, `SMTP_CRYPTO=tls`, `MAIL_FROM_EMAIL`, `MAIL_FROM_NAME`, `OTP_TTL_MINUTES=10`, `OTP_MAX_ATTEMPTS=5`, `OTP_COOLDOWN_SECONDS=60`, `AUTH_LOGIN_MAX_ATTEMPTS=5`, `AUTH_LOGIN_DECAY_SECONDS=900`.
   - Sambungkan `Config\Email::__construct()` untuk membaca env dengan guard `SMTP_PORT`: `$rawPort = (int) env('SMTP_PORT', 587); $this->SMTPPort = $rawPort > 0 ? $rawPort : 587;`, serta `protocol = 'smtp'` ketika `MAIL_DRIVER=smtp`.

---

### Lapisan 1 — Fondasi Data, DTO, & Domain Exception
1. **Migrasi `2026-12-04-000007_CreatePasswordResetTokensTable.php`:**
   - Membuat tabel `password_reset_tokens` sesuai ER Diagram (InnoDB, FK cascade, 2 composite index `(user_id, expires_at)` & `(user_id, created_at)`) beserta `down()` aman untuk rollback penuh.
2. **Migrasi `2026-12-04-000008_AddTokenVersionToUsersTable.php` (`B2`):**
   - Menambahkan kolom `token_version INT UNSIGNED NOT NULL DEFAULT 1` setelah `is_active` pada tabel `users`, beserta `down()` yang menghapus kolom tersebut dengan aman (`CoreMigrationSeederTest::testMigrationsSupportCleanRollbackAndReMigrate`).
   - Tambahkan `'token_version'` ke `UserModel::$allowedFields`.
3. **Model `PasswordResetTokenModel.php`:**
   - `$protectFields = true`, `$allowedFields = ['user_id', 'otp_hash', 'attempts', 'expires_at', 'used_at']`, `$useTimestamps = true`, `$createdField = 'created_at'`, `$updatedField = ''`.
4. **DTO `AuthenticatedUser.php`:**
   - `final readonly class AuthenticatedUser` berisi `int $id`, `string $name`, `string $email`, `?string $phone`, `string $role`, `bool $isActive`, `int $tokenVersion`, `string $createdAt`.
   - `toPublicArray(): array` mengembalikan `id`, `name`, `email`, `phone`, `role`, `is_active` (`bool`), `created_at` (ISO-8601 `DATE_ATOM`) — menjamin `password_hash` & `token_version` tidak pernah bocor ke HTTP.
5. **Domain Exception `ApiDomainException.php` + Pembaruan `ApiExceptionHandler.php` (`3A`):**
   - `ApiDomainException extends RuntimeException implements CodeIgniter\HTTP\ResponsableInterface`.
   - `getResponse(): ResponseInterface` **WAJIB** menggunakan `Services::response(null, false)` (non-shared instance agar header seperti `Retry-After` tidak bocor ke request berikutnya di `FeatureTestTrait`), merender amplop `{ status: 'error', code, message, errors }`, dan memasang semua `$this->headers`.
   - `CodeIgniter::run()` (`CodeIgniter.php:362-375`) menangkap `ResponsableInterface` di HTTP & `FeatureTestTrait` lalu menjalankan `runRequiredAfterFilters()` (`ratelimit` & `apicors`) secara otomatis.
   - Perbarui `ApiExceptionHandler::handle()` agar juga mengenali `ApiDomainException`, meneruskan `$exception->getHeaders()` + `$exception->getErrors()` + CORS headers sebagai jaring pengaman lapis kedua.

---

### Lapisan 2 — Logika Domain, Konteks Request, & Adapter Mailer
1. **`AuthContext.php` (`1A`):**
   - Menyimpan `WeakMap<RequestInterface, AuthenticatedUser>` dengan `set(RequestInterface $request, AuthenticatedUser $user): void` dan `user(RequestInterface $request): ?AuthenticatedUser`.
   - Didaftarkan di `backend/app/Config/Services.php` bersama `jwtService`, `otpMailer`, `authService`, dan `passwordResetService`.
2. **`JwtService.php`:**
   - **Fail-Closed:** Melempar `RuntimeException` jika `JWT_SECRET` kosong, placeholder `'REPLACE_WITH_...'`, atau `< 32` karakter.
   - `issueAccessToken(AuthenticatedUser $user): array{token: string, expires_in: int}` dengan klaim `iss` (`'tunas-mekar-jaya-api'`), `iat`, `exp`, `sub` (string user ID), `role`, dan `tv` (`$user->tokenVersion`, `B2`), ditandatangani HS256.
   - `decodeAccessToken(string $jwt): array{sub: int, role: string, tv: int}`:
     - Pin eksplisit `JWT::decode($jwt, new Key($secret, 'HS256'))`.
     - Validasi klaim `iss === 'tunas-mekar-jaya-api'`, `ctype_digit((string) $sub) && (int) $sub > 0`, `is_string($role)`, dan `is_int($tv) && $tv >= 1`.
     - `ExpiredException` ➔ `ApiDomainException('TOKEN_EXPIRED', ..., 401)`; semua kegagalan verifikasi/klaim lain ➔ `ApiDomainException('TOKEN_INVALID', ..., 401)`.
   - `generateRefreshToken(): array{plain: string, hash: string}` memakai `bin2hex(random_bytes(32))` + `hash('sha256', $plain)`.
3. **Port & Adapter Mailer (`backend/app/Services/Mail/`):**
   - `OtpMailerInterface::sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void`.
   - `SmtpOtpMailer`: mengirim email via `Services::email(config(Email::class), false)`; gagal kirim melempar `RuntimeException`.
   - `LogOtpMailer`: menyuntik `private readonly string $environment = ENVIRONMENT` via konstruktor agar deterministik di PHPUnit; **WAJIB fail-closed** (melempar `RuntimeException`) apabila `$this->environment === 'production'`; pada `development`/`testing` mencatat ke `log_message('info', ...)` tanpa pernah mengembalikan OTP ke respons JSON.
   - Factory `Services::otpMailer()` membaca `MAIL_DRIVER` (`smtp` default; `log` hanya diizinkan di non-production).
4. **`AuthService.php`:**
   - **Helper Jam Tunggal:** Semua timestamp ditulis dari PHP `$nowTs = time(); $nowSql = date('Y-m-d H:i:s', $nowTs);` (0 penggunaan SQL `NOW()`).
   - **Helper Guard Transaksi Manual:** Selalu `$db->resetTransStatus(); $db->transBegin();`, cek hasil tiap write & `$db->transStatus() !== false` sebelum `transCommit()`, serta rollback di `catch (Throwable)` saat `$db->transDepth > 0`.
   - **`register(array $payload)`:**
     - Normalisasi email (`strtolower(trim(...))`), paksa keras `role = 'customer'`, `is_active = 1`, `token_version = 1`.
     - Hash password memakai `defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT`.
     - Simpan user + terbitkan pasangan token dalam transaksi; tangani duplikat email pada **kedua jalur** (`catch (DatabaseException)` **dan** `$inserted === false` dengan `(int) ($db->error()['code'] ?? 0) === 1062`) ➔ rollback & lempar `422 VALIDATION_ERROR` (`errors.email`).
   - **`login(string $email, string $password)` (`2B`):**
     - Normalisasi email; cek cache throttle `login_fail_<sha256(email)>` berformat `['count' => int, 'reset_at' => int]` (maks. `AUTH_LOGIN_MAX_ATTEMPTS=5` dalam `AUTH_LOGIN_DECAY_SECONDS=900`). Jika terlampaui ➔ hitung `$retryAfter = max(1, $resetAt - time())` & lempar `429 RATE_LIMIT_EXCEEDED` dengan header `Retry-After`.
     - Verifikasi `password_verify()` (jalankan dummy `password_verify` jika user tidak ditemukan); bila salah ➔ naikkan counter `login_fail_*` & lempar `401 INVALID_CREDENTIALS`.
     - Bila `is_active !== 1` ➔ lempar `401 ACCOUNT_INACTIVE`.
     - Bila sukses ➔ hapus key cache `login_fail_*`, simpan refresh token baru, kembalikan `{ user, access_token, refresh_token, token_type, expires_in }`.
   - **`refresh(string $plainRefreshToken)` (`4A` + `ADR-2026-12-03`):**
     - Transaksi manual (`resetTransStatus()` + `transBegin()`):
       - `SELECT id, user_id, expires_at, revoked_at FROM refresh_tokens WHERE token_hash = ? FOR UPDATE`.
       - Tidak ada ➔ rollback ➔ `401 REFRESH_TOKEN_INVALID`.
       - **Cek `revoked_at !== null` LEBIH DULU** sebelum `expires_at`: update seluruh `refresh_tokens` aktif milik `user_id` (`revoked_at = ?`) ➔ cek `transStatus()` ➔ **`transCommit()` dulu** ➔ lempar `401 REFRESH_TOKEN_REUSED`.
       - Cek `strtotime($row['expires_at']) <= $nowTs` ➔ rollback ➔ `401 REFRESH_TOKEN_INVALID`.
       - Baca `users` by PK dengan `SELECT` biasa (**tanpa `FOR SHARE`** — anti-deadlock); bila tidak ada atau `is_active !== 1` ➔ revoke token ➔ commit ➔ `401 ACCOUNT_INACTIVE`.
       - Set `revoked_at = ?` pada token lama, insert token baru, cek `transStatus()`, `transCommit()`, kembalikan `{ user, access_token, refresh_token, token_type, expires_in }`.
   - **`logout(AuthenticatedUser $user, string $plainRefreshToken)` (`4A`):**
     - Eksekusi `UPDATE refresh_tokens SET revoked_at = ? WHERE token_hash = ? AND user_id = ? AND revoked_at IS NULL` (Anti-IDOR, idempoten `200`).
   - **`changePassword(AuthenticatedUser $user, string $currentPassword, string $newPassword)` (`4A` + `B2`):**
     - Verifikasi `$currentPassword` terhadap `users.password_hash`; jika salah ➔ `422 VALIDATION_ERROR` (`errors.current_password`).
     - Transaksi manual (`resetTransStatus()` + `transBegin()`):
       1. Update `users`: `password_hash = ?`, **`token_version = token_version + 1`** (`B2`), `updated_at = ?`.
       2. Cabut 100% `refresh_tokens` lama milik `$user->id` (`revoked_at = ?`).
       3. Ambil `token_version` terbaru (`$user->tokenVersion + 1` / query PK), terbitkan 1 pasangan `{ access_token, refresh_token }` baru dan insert hash-nya ke `refresh_tokens` (`4A`).
       4. Cek `transStatus()`, `transCommit()`, hapus key cache `login_fail_<sha256(email)>`, kembalikan `{ access_token, refresh_token, token_type, expires_in }`.
5. **`PasswordResetService.php` (`5A` + `A2` + `B2` + `ADR-2026-12-03`):**
   - **`forgotPassword(string $email)`:**
     - Normalisasi email, cari user aktif (`is_active = 1`). Jika tidak ditemukan / nonaktif ➔ langsung return (Controller balas `200` generik — anti-enumerasi).
     - Transaksi manual (`resetTransStatus()` + `transBegin()`):
       1. **Kunci baris user (`SELECT id FROM users WHERE id = ? FOR UPDATE`)** untuk mencegah race condition double-submit cooldown.
       2. Cek baris `password_reset_tokens` terakhir milik `user_id` (`ORDER BY id DESC LIMIT 1`): jika `$nowTs - strtotime($latest['created_at']) < OTP_COOLDOWN_SECONDS` ➔ `transRollback()` & return (tetap `200` generik).
       3. Generate OTP 6 digit (`random_int(0, 999999)`), tandai seluruh OTP aktif sebelumnya milik `user_id` (`used_at = ?`), insert baris OTP baru (`otp_hash = hash('sha256', $otp)`, `attempts = 0`, `expires_at = $expiresSql`, `created_at = $nowSql`), cek `transStatus()`, `transCommit()`, simpan `$insertedOtpId`.
     - **Pengiriman Mailer + Kompensasi (`A2`):** Di luar DB lock, panggil `$this->otpMailer->sendOtp(...)`. Jika melempar `Throwable`:
       1. Catat `log_message('error', ...)` *(bebas OTP plaintext)*.
       2. Hapus baris OTP yang gagal terkirim (`DELETE FROM password_reset_tokens WHERE id = ?`) agar user tidak terjebak cooldown 60 detik.
       3. Lempar `ApiDomainException('SERVICE_UNAVAILABLE', 'Layanan pengiriman email OTP sedang tidak tersedia. Silakan coba lagi beberapa saat.', 503)`.
   - **`resetPassword(string $email, string $otp, string $newPassword)` (`5A` + `B2`):**
     - Normalisasi email, cari user aktif (`is_active = 1`); jika tidak ada ➔ `422 VALIDATION_ERROR` (`errors.otp`).
     - Transaksi manual (`resetTransStatus()` + `transBegin()`):
       - Kunci baris terbaru: `SELECT id, otp_hash, attempts, expires_at, used_at FROM password_reset_tokens WHERE user_id = ? AND used_at IS NULL ORDER BY id DESC LIMIT 1 FOR UPDATE`.
       - Jika tidak ada baris, atau `strtotime($token['expires_at']) <= $nowTs`, atau `(int) $token['attempts'] >= $maxAttempts`:
         - Jika baris ada (expired/habis percobaan), set `used_at = ?`, cek `transStatus()`, `transCommit()`, lalu lempar `422 VALIDATION_ERROR` (`errors.otp`).
       - Bandingkan `hash_equals($token['otp_hash'], hash('sha256', $otp))`:
         - **Jika salah:** `$nextAttempts = (int) $token['attempts'] + 1`; update `attempts = $nextAttempts` (dan `used_at = ?` bila `$nextAttempts >= $maxAttempts`) ➔ cek `transStatus()` ➔ **`$db->transCommit()` DULU** ➔ baru lempar `422 VALIDATION_ERROR` (`errors.otp`).
         - **Jika benar:** update `password_reset_tokens.used_at = ?`, update `users` (`password_hash = ?`, **`token_version = token_version + 1`**, `updated_at = ?`), cabut 100% `refresh_tokens` aktif milik `user_id` (`revoked_at = ?`), cek `transStatus()`, `transCommit()`, dan **hapus key cache `login_fail_<sha256(email)>`** agar user langsung bisa login dengan sandi baru!

---

### Lapisan 3 — Gerbang Keamanan (`Filters`), Validation Rules, Thin Controller, & `Routes.php`
1. **Perbaikan Multi-Bucket `RateLimitFilter.php` (`2B`):**
   - Simpan bucket terketat (`remaining` terkecil) pada `WeakMap` tanpa pernah memanggil `unset($quotaMap[$request])` di `after()` maupun saat `429`.
   - Pada `429` di `before()`: simpan `['limit' => $limit, 'remaining' => 0]` ke `$quotaMap[$request]` dan bangun respons `429` memakai **`Services::response(null, false)`**. Di `after()`: lewati penimpaan header jika `$response->getStatusCode() === 429` (header `429` sudah akurat sejak `before()`).
2. **`AuthFilter.php` (alias `auth`):**
   - Ekstrak `Authorization: Bearer <token>`; kosong/salah format ➔ `401 UNAUTHORIZED`.
   - Verifikasi via `JwtService::decodeAccessToken($jwt)` (`TOKEN_EXPIRED` / `TOKEN_INVALID` ➔ `401`).
   - Query 1× PK `UserModel::find($claims['sub'])`:
     - Tidak ditemukan atau `(int) $userRow['is_active'] !== 1` ➔ `401 ACCOUNT_INACTIVE`.
     - `(int) $userRow['token_version'] !== $claims['tv']` (`B2`) ➔ `401 TOKEN_INVALID`.
   - Simpan `AuthenticatedUser::fromRow($userRow)` ke `Services::authContext()->set($request, $user)` (`1A`).
3. **`RoleFilter.php` (alias `role`):**
   - Baca `$user = Services::authContext()->user($request)` (0 query DB); jika `null` ➔ `401 UNAUTHORIZED`; jika `! in_array($user->role, $allowedRoles, true)` ➔ `403 FORBIDDEN`.
4. **`AuthValidationRules.php` & `AuthController.php` (Thin Controller $\le 20$ baris/aksi):**
   - Helper `extractJsonPayload(): array` menangkap `HTTPException` (`getJSON(true)`) ➔ `400 BAD_REQUEST` dan menolak body `null`/non-array.
   - Seluruh rule di `AuthValidationRules` memakai rule **`string`** eksplisit untuk semua input teks, **`max_length[72]`** untuk `login.password` & `current_password` (anti Argon2id DoS), serta **`required|string|exact_length[6]|regex_match[/^\d{6}$/]`** untuk `otp`.
   - Semua respons token & `/me` melampirkan `->removeHeader('Cache-Control')->setHeader('Cache-Control', 'no-store')->setHeader('Pragma', 'no-cache')`.
5. **`Routes.php`:**
   - Grup `api/v1/auth`:
     - `POST register` (`filter => 'ratelimit:10,60,auth_register'`)
     - `POST login` (`filter => 'ratelimit:15,60,auth_login'`)
     - `POST refresh` (`filter => 'ratelimit:30,60,auth_refresh'`)
     - `POST forgot-password` (`filter => 'ratelimit:10,60,auth_forgot'`)
     - `POST reset-password` (`filter => 'ratelimit:15,60,auth_reset'`)
     - `GET me` (`filter => 'auth'`)
     - `POST logout` (`filter => 'auth'`)
     - `PUT password` (`filter => 'auth'`)

---

## 5. Rencana Pengujian *Strict TDD* (PHPUnit)

Seluruh tes auth/OTP wajib mengisolasi & memulihkan env `JWT_SECRET` dan `MAIL_DRIVER=log` di `setUp()`/`tearDown()` (pola `CoreMigrationSeederTest.php:28-48`) agar 100% lulus di clone repositori baru tanpa konfigurasi manual:

1. **`tests/unit/JwtServiceTest.php`:**
   - Issue & decode access token valid (`sub`, `role`, `tv`, `iss`, `iat`, `exp`).
   - Fail-closed jika `JWT_SECRET` kosong, placeholder, atau `< 32` karakter.
   - Token kedaluwarsa ➔ `401 TOKEN_EXPIRED`; signature rusak / `iss` salah / `sub` non-digit / `tv` tidak valid ➔ `401 TOKEN_INVALID`.
2. **`tests/unit/OtpMailerTest.php`:**
   - `LogOtpMailer('testing')` berjalan bersih; `LogOtpMailer('production')` **melempar `RuntimeException` (fail-closed)**.
3. **`tests/feature/AuthFlowTest.php`:**
   - `POST /auth/register`: `201` auto-login (`Cache-Control: no-store`), paksa `role = 'customer'` & `is_active = 1` meski payload menyisipkan `role: "owner"`, sanitasi bebas `password_hash`/`token_version`, duplikat email `422`, JSON rusak `400`, payload non-string (`{"password":12345678}` / array) `422` tanpa crash `500`.
   - `POST /auth/login`: `200` untuk `customer`/`staff`/`owner`, sandi salah `401 INVALID_CREDENTIALS`, akun `is_active = 0` `401 ACCOUNT_INACTIVE`, throttle gagal login per-email `429 RATE_LIMIT_EXCEEDED` + `Retry-After` (termasuk verifikasi header tidak bocor ke request berikutnya), validasi `password > 72` karakter `422`.
   - `POST /auth/refresh`: rotasi sukses `200`, token expired `401 REFRESH_TOKEN_INVALID`, **Strict Reuse Detection** (token lama dipakai ulang — belum maupun sudah expired — mencabut seluruh sesi aktif user di DB & merespons `401 REFRESH_TOKEN_REUSED`).
   - `GET /auth/me`: `200` data `UserProfile` (`Cache-Control: no-store`, ISO-8601 `created_at`); `401 ACCOUNT_INACTIVE` seketika setelah `is_active = 0`.
   - `POST /auth/logout`: `200` (`data: null`) mencabut token sendiri; mencoba logout dengan `refresh_token` user lain tidak mencabut sesi user lain (Anti-IDOR).
   - `PUT /auth/password`: `current_password` salah ➔ `422 VALIDATION_ERROR` (`errors.current_password`); sukses ➔ `200` mencabut 100% refresh token lama, **seketika membatalkan Access Token lama via `token_version` (`B2`)**, dan menerbitkan pasangan token baru yang langsung valid (`4A`).
4. **`tests/feature/PasswordResetTest.php`:**
   - `POST /auth/forgot-password`: email tak terdaftar & terdaftar sama-sama `200` (`data: null`, tanpa OTP di JSON); *cooldown* 60 detik menahan OTP ganda (`5A`); **simulasi kegagalan SMTP ➔ `503 SERVICE_UNAVAILABLE` + baris OTP terhapus sehingga percobaan ulang tidak terkena cooldown (`A2`)**.
   - `POST /auth/reset-password`: format OTP ilegal (`"-12345"`, `"12.345"`, integer `123456`) ➔ `422`; OTP benar ➔ `200`, `used_at` terisi, sandi berubah, 100% `refresh_tokens` tercabut, **Access Token lama langsung ditolak `401 TOKEN_INVALID` (`B2`)**, dan **cache `login_fail_*` terhapus sehingga user langsung bisa login**; OTP salah 1–4× ➔ `422` dan `attempts` bertambah persisten di DB (anti-rollback); OTP salah ke-5× ➔ `used_at` terisi (hangus); OTP kedaluwarsa ➔ `422`.
5. **`tests/feature/RbacFilterTest.php`:**
   - Wajib memanggil `Services::resetSingle('routes')` di `tearDown()` setelah `$this->withRoutes(...)`.
   - Rute `auth`: tanpa token / rusak / expired / `token_version` usang / `is_active = 0` ➔ `401` sesuai kode granular.
   - Rute `auth` + `role:owner`: `customer`/`staff` ➔ `403 FORBIDDEN`, `owner` ➔ `200`.
   - Rute `auth` + `role:staff,owner`: `customer` ➔ `403 FORBIDDEN`, `staff`/`owner` ➔ `200`.
   - 0 kebocoran `AuthContext` saat request `owner` dan `Guest` dijalankan berurutan dalam 1 method test (`1A`).
6. **Regresi Eksisting:** `CoreMigrationSeederTest` (+ rollback/remigrate 8 migrasi), `HealthEndpointTest` (+ tes `FeatureTestTrait` end-to-end bahwa respons `429` pada rute auth mempertahankan `X-RateLimit-Limit: 15` & `X-RateLimit-Remaining: 0`), `ErrorHandlingTest` (+ `ApiDomainException` & headers), `ApiResponseTraitTest`, `HealthServiceTest` tetap **100% HIJAU**.

### Perintah Verifikasi
```powershell
# 1. Lint PHP (0 error & 0 warning)
Get-ChildItem backend/app, backend/tests -Recurse -Filter *.php | ForEach-Object { php -l $_.FullName }

# 2. Validasi JSON OpenAPI
php -r "json_decode(file_get_contents('docs/api/openapi.json'), true, 512, JSON_THROW_ON_ERROR); echo 'OpenAPI JSON OK';"

# 3. Jalankan seluruh suite PHPUnit pada database uji terisolasi
cd backend; composer test
```

---

## 6. Sisi Gelap & Biaya Laten (*Hidden Cost Disclosure*)
1. **Dependensi Baru (`firebase/php-jwt`):** Sangat ringan dan standar industri PHP, tetapi `composer.lock` wajib di-commit sinkron agar semua laptop tim (PHP 8.2–8.5) konsisten.
2. **Biaya 1 Query PK per Request Terproteksi (`AuthFilter`):** Memeriksa `is_active = 1` dan `token_version` (`B2`) menambah 1 query PK `O(1)` per request terproteksi. Harga ini sangat kecil dibanding manfaatnya: penonaktifan akun `Staff` oleh `Owner` serta ganti/reset sandi langsung mematikan sesi perangkat lama dalam **0 detik**.
3. **Disiplin Transaksi Manual (`resetTransStatus` + `transBegin` + `transStatus()` Check):** Wajib diterapkan konsisten pada `register`, `refresh`, `changePassword`, `forgotPassword`, dan `resetPassword` agar tetap aman saat `DBDebug = false` di `production` sekaligus mencegah rollback pada penghitung `attempts` OTP dan *Strict Reuse Detection*.
4. **Trade-Off Fail-Loud `503` pada Kegagalan SMTP (`A2`):** Jika server SMTP sedang down/salah konfigurasi, email terdaftar mengembalikan `503` sedangkan email tak terdaftar mengembalikan `200` — ini adalah *accepted trade-off* sadar demi kejelasan UX & diagnosis cepat saat demo maupun operasional, sembari membersihkan baris OTP gagal agar user tidak terjebak cooldown 60 detik.
5. **Kontrak Wajib ke `E1-S2b` (Mobile Flutter):**
   - Interceptor Dio wajib memakai *single-flight refresh lock* agar request paralel tidak memicu *Strict Reuse Detection*.
   - Setelah `PUT /api/v1/auth/password` sukses (`4A`), Flutter wajib langsung menimpa `access_token` & `refresh_token` di `flutter_secure_storage` dengan pasangan token baru dari respons server.
