# Tech Spec: Backend REST API Ulasan, Foto Testimoni, Agregasi Rating, & Moderasi Owner (E3-S2a)

- **GitHub Issue:** #47 (`E3-S2a`, Fase 1/2 dari Epik `E3-S2` — `docs/epics/e3-s2-reviews-photos-moderation.md`)
- **Branch:** `feature/issue-47-backend-reviews-photos-moderation`
- **Acuan:** `PRD.md` (`FR-27`, `FR-10`, `FR-23`, `RULE-11`, `RULE-12`, `RULE-13`, `DEC-21`), `ARCHITECTURE.md` (`[ADR-2026-12-07-H]`)

---

## 1. Skema Database & Migrasi (`2026-12-07-000014_CreateReviewsAndRatingColumns.php`)

1. **`products` (Penambahan Kolom Cache Agregat):**
   - `rating_avg DECIMAL(3,2) UNSIGNED NOT NULL DEFAULT 0.00` (after `butuh_kemasan_protektif`)
   - `review_count INT UNSIGNED NOT NULL DEFAULT 0` (after `rating_avg`)
2. **`reviews`:**
   - `id` `BIGINT UNSIGNED PK AUTO_INCREMENT`
   - `order_id` `BIGINT UNSIGNED NOT NULL` FK -> `orders.id ON DELETE CASCADE`
   - `order_item_id` `BIGINT UNSIGNED NOT NULL` FK -> `order_items.id ON DELETE CASCADE` (`UNIQUE KEY`)
   - `product_id` `BIGINT UNSIGNED NOT NULL` FK -> `products.id ON DELETE CASCADE`
   - `user_id` `BIGINT UNSIGNED NOT NULL` FK -> `users.id ON DELETE CASCADE`
   - `rating` `TINYINT UNSIGNED NOT NULL` (`1..5`)
   - `comment` `TEXT NULL` (opsional, maks. `1000` karakter UTF-8 setelah `strip_tags()` & sanitasi karakter kontrol)
   - `is_hidden` `TINYINT(1) UNSIGNED NOT NULL DEFAULT 0`
   - `hidden_reason` `VARCHAR(255) NULL`
   - `hidden_by` `BIGINT UNSIGNED NULL` FK -> `users.id ON DELETE SET NULL`
   - `hidden_at` `DATETIME NULL`
   - `created_at` `DATETIME NOT NULL`, `updated_at` `DATETIME NOT NULL`
   - **Indeks:** `UNIQUE (order_item_id)`, `KEY (order_id)`, `KEY (product_id, is_hidden, created_at)`, `KEY (user_id, created_at)`, `KEY (is_hidden, created_at)`
3. **`review_images`:**
   - `id` `BIGINT UNSIGNED PK AUTO_INCREMENT`
   - `review_id` `BIGINT UNSIGNED NOT NULL` FK -> `reviews.id ON DELETE CASCADE`
   - `image_url` `VARCHAR(255) NOT NULL`
   - `sort_order` `TINYINT UNSIGNED NOT NULL DEFAULT 0`
   - `created_at` `DATETIME NOT NULL`
   - **Indeks:** `KEY (review_id, sort_order)`

---

## 2. Desain Layer & Kontrak Endpoint API (`/api/v1`)

### 2.1 Rute & RBAC Filter (`backend/app/Config/Routes.php`)
1. `GET /api/v1/products/(:segment)/reviews` -> `ProductReviewController::index/$1` (Publik `Guest`/`Customer`, hanya `is_hidden = 0`; wajib `INNER JOIN categories c ON c.id = p.category_id` dengan `p.deleted_at IS NULL AND p.is_active = 1 AND c.is_active = 1`, jika tidak `404 NOT_FOUND`).
2. `POST /api/v1/orders/(:num)/items/(:num)/review` -> `OrderReviewController::create/$1/$2` (`['auth', 'role:customer', 'ratelimit:30,60,review_write']`).
3. `GET /api/v1/admin/reviews` -> `AdminReviewController::index` (`['auth', 'role:staff,owner', 'ratelimit:60,60,admin_reviews_list']`).
4. `PATCH /api/v1/admin/owner/reviews/(:num)/visibility` -> `AdminReviewController::updateVisibility/$1` (`['auth', 'role:owner', 'ratelimit:30,60,owner_review_moderation']`).

> **Catatan `Routes.php`:** Rute `products/(:segment)/reviews` didaftarkan **di atas** `products/(:segment)` agar segmen `/reviews` tidak tertangkap sebagai `$idOrSlug`. Seluruh controller memakai `parsePositiveId()` pada parameter ID.

### 2.2 Storage Gambar, Keamanan Multipart/JSON, & Zero Orphan File
- `Services::reviewImageStorage()` me-reuse `LocalProductImageStorage(FCPATH . 'uploads' . DIRECTORY_SEPARATOR . 'reviews', '/uploads/reviews')`, disertai `.htaccess` (non-index & blokir eksekusi skrip) serta `.gitignore` di `backend/public/uploads/reviews/`.
- `OrderReviewController::create` mendeteksi mode JSON (`str_contains($contentType, 'application/json')` -> `HttpRequestSupport::decodeJsonObjectBody()`, `rating` wajib `is_int` `1..5`) vs mode `multipart/form-data` / form-urlencoded (`$_POST !== [] || $files !== [] || str_contains($ct, 'multipart/form-data') || str_contains($ct, 'application/x-www-form-urlencoded')`, `rating` string bulat `/^[1-5]$/`). Jika `CONTENT_LENGTH > 0` namun `$_POST` dan `$_FILES` kosong pada multipart, tolak `422` (`Ukuran unggahan melebihi batas server.`).
- Normalisasi file dari `$request->getFiles()`: mendukung key `'images'` baik `UploadedFile` tunggal maupun `list<UploadedFile>` (`images[]`), menyaring `UPLOAD_ERR_NO_FILE`, menolak key file tak dikenal, dan membatasi jumlah `<= 3` sebelum I/O.
- `comment` disanitasi dari karakter kontrol (`[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]`) dan HTML tags (`strip_tags()`), maks. `1000` karakter UTF-8.
- **Zero Orphan Cleanup:** Loop penyimpanan `$this->storage->store($file)` DAN transaksi DB dibungkus satu `try/catch` yang memanggil `$this->storage->delete(...)` atas semua `$storedUrls` bila file ke-2/ke-3 gagal (error key dipetakan ke `'images'`, termasuk pesan khusus `UPLOAD_ERR_INI_SIZE`/`UPLOAD_ERR_FORM_SIZE`) atau transaksi DB rollback.

### 2.3 Kontrak DTO, Masking Privasi, Transaksi, & Anti-Deadlock
- **Public Review DTO (`ReviewDto::forPublic`):** `{ id, product_id, reviewer_name (masked mis. "R***a"), rating, comment, images: [{id, image_url, sort_order}], created_at }` — **zero PII** (`user_id`, `email`, `phone`, `order_id`, `order_item_id`, `is_hidden`, `hidden_reason`, `hidden_by`, `hidden_at` tidak pernah dikembalikan ke publik).
- **Customer Order Item Review DTO (`ReviewDto::forCustomerOrder`):** `{ id, order_id, order_item_id, product_id, rating, comment, is_hidden, images, created_at }`.
- **Admin Review DTO (`ReviewDto::forAdmin`):** `{ id, order_id, order_code, order_item_id, product_id, product_name, product_slug, customer: {id, name, email}, rating, comment, is_hidden, hidden_reason, hidden_by, hidden_at, images, created_at, updated_at }`.
- **Anti-Deadlock Submit (`submitReview()`):**
  - `SELECT * FROM orders WHERE id = ? FOR UPDATE` -> cek `$order['user_id'] === $userId` (`404 ORDER_NOT_FOUND`), cek `$order['status'] === 'completed'` (`409 ORDER_NOT_COMPLETED`).
  - `SELECT * FROM order_items WHERE id = ? AND order_id = ? FOR UPDATE` -> `404 ORDER_ITEM_NOT_FOUND`.
  - `SELECT id FROM reviews WHERE order_item_id = ? LIMIT 1` **(TANPA `FOR UPDATE` agar bebas InnoDB Supremum Gap-Lock Deadlock `1213`!)** -> `409 REVIEW_ALREADY_EXISTS`; plus tangkap SQL `1062` pada `INSERT` -> `409 REVIEW_ALREADY_EXISTS`.
  - `SELECT id FROM products WHERE id = ? FOR UPDATE` (tetap mengizinkan ulasan untuk produk yang di-soft-delete pasca pembelian per `RULE-12`).
  - Insert `reviews`, insert `review_images`, jalankan `recalculateProductRatingLocked(int $productId)` (`COUNT(*)` & `COALESCE(ROUND(AVG(rating), 2), 0.00)` dari `is_hidden = 0` -> update `products.rating_avg` & `review_count`).
- **Moderasi `Owner` (`moderateVisibility()`):**
  - Idempoten (`200 OK`). Saat `is_hidden = true`, `hidden_reason` wajib (`5..255` chars UTF-8 setelah `strip_tags()` & normalisasi spasi). Saat `is_hidden = false`, reset `hidden_reason = null`, `hidden_by = null`, `hidden_at = null`. Kunci baris `reviews` & `products` (`FOR UPDATE`), lalu jalankan `recalculateProductRatingLocked()`.

### 2.4 Pengayaan Kontrak Eksisting (`StorefrontCatalogService`, `OrderQuerySupport`, & `OpenAPI`)
- `StorefrontCatalogService::formatProduct()` menyertakan `'rating_avg' => round((float) ($row['rating_avg'] ?? 0), 2)` dan `'review_count' => (int) ($row['review_count'] ?? 0)`. `ProductModel::$allowedFields` tetap bebas dari `rating_avg`/`review_count`.
- `StorefrontCatalogService::getProductDetail()` menyertakan `'rating_breakdown'` (`(object)` keys `'5'..'1'`) dan `'recent_reviews'` (maks. 3 ulasan terbaru `is_hidden = 0`, masked + batch-loaded `review_images`).
- `OrderQuerySupport::loadOrderItemsMap()` + `attachReviewsToItems()` dipakai seragam oleh `OrderTrackingService` (`listCustomerOrders` & `confirmReceived`), `OrderPaymentService` (`hydrateOrderDto`), dan `AdminOrderService` (`getOrderDetail` & `updateOrderStatus`), lalu `OrderDto::fromRows()` menyematkan `'review' => $item['review'] ?? null` tanpa memecah `CheckoutService::create()`.
- Pada `docs/api/openapi.json`, field baru pada `StorefrontProduct`, `StorefrontProductDetail`, dan `OrderItemDto` **hanya** ditambahkan ke `properties` (tidak dimasukkan ke array `required` eksisting agar `breaking_change_detector.py` `0 Breaking Changes`).

---

## 3. Rencana Implementasi & Verifikasi
- **Strict TDD:** `ReviewServiceTest.php` & `ReviewsAndModerationApiTest.php` ditulis dan dijalankan gagal (Red) sebelum implementasi produksi.
- **Verification:** `php -l`, `composer test`, `api_linter.py` (`0 Errors`), `breaking_change_detector.py` (`0 Breaking Changes`), `contract_drift_auditor.py`, & Adversarial Code Review `CLEAN`.
