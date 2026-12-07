# Tech Spec: Backend REST API Voucher Diskon Non-Stackable & Rekomendasi Produk Pelengkap (E3-S3a)

- **GitHub Issue:** #51 (`E3-S3a`, Fase 1/2 dari Epik `E3-S3` — `docs/epics/e3-s3-vouchers-recommendations.md`)
- **Branch:** `feature/issue-51-backend-vouchers-recommendations`
- **Acuan:** `PRD.md` (`FR-28`, `FR-10`, `FR-13`, `RULE-11`, `RULE-14`, `DEC-20`), `ARCHITECTURE.md`

---

## 1. Skema Database (`2026-12-08-000015_CreateVouchersTable.php`)
- **Tabel `vouchers`:**
  - `id` (`BIGINT UNSIGNED PK AI`)
  - `code` (`VARCHAR(40) NOT NULL`, `UNIQUE uq_vouchers_code`) — dinormalisasi uppercase `^[A-Z0-9_-]{3,40}$`
  - `name` (`VARCHAR(120) NOT NULL`)
  - `description` (`VARCHAR(255) NULL`)
  - `discount_type` (`VARCHAR(16) NOT NULL` — `'fixed'` | `'percentage'`)
  - `discount_value` (`BIGINT UNSIGNED NOT NULL`)
  - `max_discount_amount` (`BIGINT UNSIGNED NULL`)
  - `min_purchase` (`BIGINT UNSIGNED NOT NULL DEFAULT 0`)
  - `quota` (`INT UNSIGNED NOT NULL`)
  - `used_count` (`INT UNSIGNED NOT NULL DEFAULT 0`)
  - `starts_at` (`DATETIME NOT NULL`, UTC)
  - `expires_at` (`DATETIME NOT NULL`, UTC)
  - `is_active` (`TINYINT(1) UNSIGNED NOT NULL DEFAULT 1`)
  - `created_by` (`BIGINT UNSIGNED NULL`, FK `users.id` `ON DELETE SET NULL`)
  - `created_at` (`DATETIME NOT NULL`), `updated_at` (`DATETIME NOT NULL`)
  - Index `idx_vouchers_active_period (is_active, starts_at, expires_at)`
- **Alter tabel `orders` & `OrderModel`:**
  - Tambah `voucher_id` (`BIGINT UNSIGNED NULL` setelah `voucher_code`) + `KEY idx_orders_voucher_id` + `FK fk_orders_voucher_id -> vouchers(id) ON DELETE SET NULL ON UPDATE CASCADE`.
  - Tambahkan `'voucher_id'` ke `OrderModel::$allowedFields`.
  - **Urutan `down()` Migrasi:** `dropForeignKey('orders', 'fk_orders_voucher_id')` -> drop index `idx_orders_voucher_id` -> `dropColumn('orders', 'voucher_id')` -> `dropTable('vouchers', true)`.

---

## 2. Kontrak Endpoint, Validasi, & RBAC
1. **`GET /api/v1/admin/owner/vouchers`** (`auth, role:owner, ratelimit:60,60,owner_vouchers_list`)
   - Query: `page` (`>=1`), `per_page` (`1..50`), `status` (`all|active|inactive|expired`), `q` (`<= 100` char, menggunakan `escapeLikeString` + `ESCAPE '!'` agar `_` dan `%` literal).
   - Filter mutually exclusive berbasis `$nowUtc`: `expired` (`expires_at <= $nowSql`), `active` (`is_active = 1 AND expires_at > $nowSql`), `inactive` (`is_active = 0 AND expires_at > $nowSql`).
2. **`POST /api/v1/admin/owner/vouchers`** (`auth, role:owner, ratelimit:30,60,owner_vouchers_write`) -> `201`
   - Validasi ketat tipe JSON: `code` (`^[A-Z0-9_-]{3,40}$`), `name` (`3..120` char), `description` (`null` or `<= 255` char), `discount_type` (`'fixed'|'percentage'`), `quota` (`int` `1..1000000`), `min_purchase` (`int` `0..1000000000`).
   - Jika `percentage`: `discount_value` (`int` `1..100`), `max_discount_amount` (`null` or `int` `1000..1000000000`).
   - Jika `fixed`: `discount_value` (`int` `1000..1000000000`), `max_discount_amount` wajib `null` (tolak `422` bila diisi).
   - `starts_at`, `expires_at`: wajib format ISO-8601/RFC3339 dengan zona waktu eksplisit (`Z` atau `[+-]HH:MM`), valid secara kalender, dikonversi `->setTimezone(new DateTimeZone('UTC'))` sebelum disimpan, dan `expires_at > starts_at`. Tangkap duplicate entry (`1062`) -> `409 VOUCHER_CODE_EXISTS`.
3. **`PUT /api/v1/admin/owner/vouchers/{id}`** (`auth, role:owner, ratelimit:30,60,owner_vouchers_write`) -> `200`
   - Jalankan di transaksi DB dengan `SELECT * FROM vouchers WHERE id = ? FOR UPDATE`.
   - Tolak `422` bila `quota < used_count`.
   - Tolak `409 VOUCHER_CODE_IMMUTABLE` bila `code` diubah saat `used_count > 0` atau `EXISTS (SELECT 1 FROM orders WHERE voucher_id = ?)`.
4. **`PATCH /api/v1/admin/owner/vouchers/{id}/toggle`** (`auth, role:owner, ratelimit:30,60,owner_vouchers_write`)
   - Decode via `HttpRequestSupport::decodeJsonObjectBody(..., true)`: bila key `is_active` dikirim wajib `is_bool` (`422` jika bukan boolean); bila kosong, flip `!$currentIsActive`.
5. **`POST /api/v1/checkout/validate-voucher`** (`auth, role:customer, ratelimit:30,60,checkout_voucher_validate`)
   - Body: `{ "code": "PANEN10", "subtotal": 185000, "shipping_cost": 0, "protective_packaging_fee": 0 }` (`subtotal` wajib `int >= 1`, `shipping_cost` & `protective_packaging_fee` wajib `int >= 0`, `code` string sesuai `^[A-Z0-9_-]{3,40}$`).
   - Output memakai `VoucherDto::forCustomerValidation()` (tanpa field internal `quota`, `used_count`, `created_by`, `is_active`).
6. **`POST /api/v1/checkout`** (`auth, role:customer, ratelimit:20,60,checkout_create`)
   - Non-Stackable (`RULE-14`, `DEC-20`): tolak `422` bila key `voucher_codes` dikirim di payload, atau bila `voucher_code` bukan `string|null`. String whitespace kosong dinormalisasi ke `null`; string non-kosong wajib cocok `^[A-Z0-9_-]{3,40}$` (`422` untuk koma/multi-kode).
   - Catat `voucher_code` opsional pada requestBody `/api/v1/checkout` dan definisi lengkap 5 endpoint baru di `docs/api/openapi.json`.

---

## 3. Invariant Transaksi, Kuota, & Midtrans Sync
- **Urutan Lock & Write Anti-Deadlock:**
  - Checkout: `cart_items FOR UPDATE` -> `products ORDER BY id ASC FOR UPDATE` + hitung `$subtotal` -> validasi & kunci `vouchers FOR UPDATE` (sebelum `UPDATE products SET stock = stock - ?` agar kegagalan voucher tidak melakukan write `products` sebelum rollback) -> `UPDATE vouchers SET used_count = used_count + 1, updated_at = ? WHERE id = ? AND used_count < quota` (wajib `affectedRows() === 1`) -> `UPDATE products`.
  - Restore pembatalan/expiry (`OrderPaymentService::restoreLockedOrderStock`): `orders FOR UPDATE` -> `products ORDER BY id ASC FOR UPDATE` -> bila `($lockedOrder['stock_restored_at'] ?? null) === null` dan `(int) ($lockedOrder['voucher_id'] ?? 0) > 0`, jalankan `UPDATE vouchers SET used_count = GREATEST(0, used_count - 1), updated_at = ? WHERE id = ?`.
- **Rumus Diskon Integer Eksak & Proteksi `gross_amount >= 1`:**
  - Syarat `min_purchase` & basis perhitungan diskon murni terhadap `subtotal` produk.
  - `'fixed'` -> `$discountValue`; `'percentage'` -> `intdiv($subtotal * $discountValue, 100)` (eksak tanpa float IEEE-754), lalu `min(..., $maxDiscountAmount)` bila ada, lalu `min(..., $subtotal)`.
  - Proteksi Midtrans `gross_amount >= 1`: `$totalBeforeDiscount = $subtotal + $shippingCost + $totalProtectiveFee`; `$discountAmount = min($cappedSubtotalDiscount, max(0, $totalBeforeDiscount - 1))` sehingga `total_amount >= 1` selalu valid dan `OrderPaymentService::buildSnapPayload()` tidak melempar `ORDER_TOTAL_MISMATCH`.
- **Rekomendasi Pelengkap (`StorefrontCatalogService`):**
  - `getHighlights()`: `complementary_products` mengurutkan `CASE WHEN p.stock > 0 THEN 0 ELSE 1 END ASC, p.id DESC` pada query non-protektif maupun fallback.
  - `getProductDetail()`: `related_products` memprioritaskan `(p.stock > 0) DESC` dahulu, lalu jika produk utama tanaman hidup (`butuh_kemasan_protektif === 1`) utamakan `p.butuh_kemasan_protektif = 0` baru `p.category_id = ?`; selain itu utamakan `p.category_id = ?` baru pelengkap lainnya.

---

## 4. Rencana Strict TDD & OpenAPI
- Unit Test: `VoucherServiceTest` (kalkulasi diskon fixed/percentage + cap + guard `gross_amount >= 1`, validasi periode/kuota/min_purchase/owner rules).
- Feature/HTTP/DB Test: `VouchersAndCheckoutDiscountApiTest` (RBAC Owner vs Staff/Customer, CRUD + toggle + validate-voucher, Checkout + voucher reserve `used_count`, Snap `gross_amount` + `DISCOUNT` item_details, pembatalan/expiry memulihkan `used_count` 1x, tolak multi-kode non-stackable, serta rekomendasi pelengkap prioritaskan `stock > 0`).
- OpenAPI: `docs/api/openapi.json` divalidasi dengan `api_linter.py` (`0 Errors`), `breaking_change_detector.py` (`0 Breaking Changes`), dan `code_sync_checker.py`.
