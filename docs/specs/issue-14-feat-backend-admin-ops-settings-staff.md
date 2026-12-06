# Tech Spec — Issue #14 (`E2-S2a`): Backend Admin Operational Dashboard, Owner Store Settings, & Staff Management

- **Issue:** #14 (`E2-S2a`)
- **Branch:** `feature/issue-14-backend-admin-ops-settings-staff`
- **Epik:** [e2-s2-admin-dashboard-settings-staff.md](../epics/e2-s2-admin-dashboard-settings-staff.md)
- **Database Migration:** Tidak ada (0 migrasi baru; tabel `store_settings`, `users`, `products`, `refresh_tokens` terverifikasi ada di MySQL sejak `E1-S1`).

## 1. Kontrak Endpoint & RBAC

| Method | Path | Filter | Status |
| :--- | :--- | :--- | :---: |
| `GET` | `/api/v1/admin/dashboard` | `['auth', 'role:staff,owner']` | `200` |
| `GET` | `/api/v1/admin/store-settings` | `['auth', 'role:owner']` | `200` |
| `PUT` | `/api/v1/admin/store-settings` | `['auth', 'role:owner', 'ratelimit:20,60,admin_store_settings_write']` | `200` |
| `GET` | `/api/v1/admin/staff` | `['auth', 'role:owner']` | `200` |
| `POST` | `/api/v1/admin/staff` | `['auth', 'role:owner', 'ratelimit:20,60,admin_staff_write']` | `201` |
| `PUT` | `/api/v1/admin/staff/{id}` | `['auth', 'role:owner', 'ratelimit:30,60,admin_staff_write']` | `200` |
| `PATCH` | `/api/v1/admin/staff/{id}/status` | `['auth', 'role:owner', 'ratelimit:30,60,admin_staff_write']` | `200` |

## 2. Arsitektur Lapisan (Thin Controller ➔ Service ➔ Model/DB)

### 2.1 Models
- `backend/app/Models/StoreSettingsModel.php`: tabel `store_settings`, PK `id`, `useAutoIncrement = false`, timestamps `created_at`/`updated_at`.
- Gunakan `UserModel` & `RefreshTokenModel` eksisting.

### 2.2 Services
- `backend/app/Services/AdminDashboardService.php`:
  - `getSummary(): array`:
    - Katalog (query efisien pada `products` dengan `LEFT JOIN categories`):
      - `active_products_count`: `deleted_at IS NULL AND is_active = 1`
      - `low_stock_products_count`: `deleted_at IS NULL AND is_active = 1 AND stock <= 5`
      - `archived_products_count`: `deleted_at IS NOT NULL`
      - `low_stock_products`: maks. 5 item (`deleted_at IS NULL AND is_active = 1 AND stock <= 5`, urut `stock ASC, id ASC`) dengan `{id, name, category_name, stock, price}`.
    - Staff: `active_staff_count` (`role = 'staff' AND is_active = 1`).
    - Pesanan (forward-compatible): cek `$this->db->tableExists('orders')`. Jika `false`, kembalikan `orders_module_ready: false`, `today_orders_count: 0`, `pending_process_orders_count: 0`, `pending_cancellation_requests_count: 0`.
- `backend/app/Services/AdminStoreSettingsService.php`:
  - `getSettings(): array`: baca singleton `id = 1`; jika kosong (mis. DB uji belum di-seed), kembalikan `404 STORE_SETTINGS_NOT_FOUND` atau auto-bootstrap default? -> **Keputusan:** kembalikan `404 NOT_FOUND` bila tidak ada pada `GET`, atau pastikan seeder `StoreSettingsSeeder` ada dan pada `PUT` lakukan upsert singleton `id = 1` dalam transaksi jika belum ada.
  - `updateSettings(array $payload): array`: validasi & normalisasi `store_name` (2–120), `origin_province_id`/`origin_city_id`/`origin_subdistrict_id` (`null` atau int `>= 1`), `origin_label` (`null` atau string <= 255), `protective_packaging_fee` (int `0..10000000`), `whatsapp_number` (8–20 digit/karakter valid, dinormalisasi bersih), `store_address` (5–1000).
- `backend/app/Services/AdminStaffService.php`:
  - `listStaff(array $filters): array`: filter `role = 'staff'`, `status` (`all|active|inactive`), `search` (`escapeLikeString` pada `name` / `email` / `phone`), paginasi `page` (`1..100000`), `per_page` (`1..50`, default `20`).
  - `createStaff(array $payload): array`: normalisasi email lowercase, cek unik (`409 EMAIL_TAKEN` + catch MySQL `1062`), hash `password_hash($password, PASSWORD_BCRYPT)`, paksa `role = 'staff'`, `is_active = 1`, `token_version = 1`.
  - `updateStaff(int $id, array $payload): array`: dalam transaksi DB, `SELECT * FROM users WHERE id = ? AND role = 'staff' FOR UPDATE` (jika tidak ada -> `404 NOT_FOUND`). Update `name`, `phone`, `is_active`, dan opsional `password`. Jika `password` diubah ATAU `is_active` berubah menjadi `false`, naikkan `token_version = token_version + 1` dan revoke semua `refresh_tokens` aktif (`revoked_at IS NULL`).
  - `updateStaffStatus(int $id, bool $isActive): array`: dalam transaksi DB, `SELECT * FROM users WHERE id = ? AND role = 'staff' FOR UPDATE` (jika tidak ada -> `404 NOT_FOUND`). Update `is_active`; jika `!$isActive`, naikkan `token_version` & revoke semua `refresh_tokens` aktif.

### 2.3 Controllers & Services Registration
- `backend/app/Controllers/Api/V1/AdminDashboardController.php`
- `backend/app/Controllers/Api/V1/AdminStoreSettingsController.php`
- `backend/app/Controllers/Api/V1/AdminStaffController.php`
- Daftarkan factory di `backend/app/Config/Services.php` dan rute di `backend/app/Config/Routes.php`.

## 3. Strategi Pengujian Strict TDD (PHPUnit)
- `backend/tests/feature/AdminOpsSettingsStaffTest.php`:
  1. Matriks RBAC penuh (`Guest` 401, `Customer` 403, `Staff` 200 dashboard & 403 store-settings/staff, `Owner` 200/201 semua endpoint).
  2. `GET /admin/dashboard`: akurasi metrik katalog (`active`, `low_stock`, `archived`, daftar top 5 low-stock terurut stok terendah) dan `orders_module_ready: false`.
  3. `GET/PUT /admin/store-settings`: validasi 422 (biaya negatif, WA tidak valid, alamat pendek) dan simpan sukses `protective_packaging_fee`, `origin_*_id`, `origin_label`.
  4. `GET/POST/PUT/PATCH /admin/staff`: buat staff baru -> bisa login, duplicate email -> `409 EMAIL_TAKEN`, isolasi target (`PUT`/`PATCH` ID milik `owner`/`customer` -> `404`), dan **instant session revocation** (nonaktifkan staff -> access token lama langsung ditolak `401` di `/auth/me` & refresh token lama ditolak `401`).
