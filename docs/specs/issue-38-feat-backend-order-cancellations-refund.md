# Tech Spec — Issue #38: Backend API Pembatalan Bertingkat & Pusat Persetujuan Refund Eksklusif `Owner` (`E2-S8a`)

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#38`
- **Branch Resmi:** `feature/issue-38-backend-order-cancellations-refund`
- **Domain Modul:** `Orders` (`OrderCancellationService`, `OrderPaymentService`, `OrderQuerySupport`, `OrderTrackingController`, `AdminOwnerCancellationController`, `OrderDto`, `docs/api/openapi.json`)
- **Hasil Akhir Terukur (5 Endpoint):**
  1. `POST /api/v1/orders/{id}/cancel` (`['auth', 'role:customer', 'ratelimit:20,60,order_cancel']`) — Batal instan untuk `pending_payment` atau pengajuan batal ber-alasan untuk `processing` (`paid`).
  2. `GET /api/v1/admin/owner/cancellations` (`['auth', 'role:owner', 'ratelimit:60,60,owner_cancellations_list']`) — Daftar antrean persetujuan batal & status refund terpaginasi (`tab`, `page`, `per_page`, `q`), default `tab = 'pending'`.
  3. `POST /api/v1/admin/owner/cancellations/{id}/approve` (`['auth', 'role:owner', 'ratelimit:30,60,owner_cancellation_action']`) — Menyetujui `cancel_requested` (`paid`) -> `cancelled`, memulihkan stok atomik (`stock_restored_at IS NULL`), menetapkan `refund_status = $locked['refund_status'] ?? 'pending'`, serta mencatat `cancellation_reviewed_by` & `cancellation_reviewed_at`.
  4. `POST /api/v1/admin/owner/cancellations/{id}/reject` (`['auth', 'role:owner', 'ratelimit:30,60,owner_cancellation_action']`) — Menolak `cancel_requested` (`paid`) -> kembali ke `processing` tanpa menyentuh stok, mempertahankan `cancellation_reason` & `cancellation_requested_at` sebagai audit trail, dan mencatat `cancellation_reviewed_by` & `cancellation_reviewed_at`.
  5. `PATCH /api/v1/admin/owner/cancellations/{id}/refund` (`['auth', 'role:owner', 'ratelimit:30,60,owner_cancellation_action']`) — Memperbarui `refund_status` dari `pending` -> `completed` (`RULE-8`).

## 2. Matriks State Machine & Keputusan Arsitektural (`DECISION`)
1. **`POST /api/v1/orders/{id}/cancel` pada `pending_payment` yang sudah melewati `expires_at` (`DECISION`):**
   - Di dalam transaksi `SELECT * FROM orders WHERE id = ? FOR UPDATE`, cek `OrderQuerySupport::isExpired($locked, $nowUtc)` lebih dulu.
   - Jika sudah kedaluwarsa (`expires_at <= nowUtc`): lakukan transisi expire atomik (`status = 'cancelled'`, `payment_status = 'expired'`, `cancellation_reason = 'Melewati batas waktu pembayaran 1 jam.'`, `refund_status = null`, `cancelled_at = $locked['cancelled_at'] ?? $nowSql`, pulihkan stok atomik via `restoreLockedOrderStock`), **commit** transaksi, lalu kembalikan **`409 ORDER_PAYMENT_EXPIRED`** (konsisten dengan `OrderPaymentService::createOrGetPaymentToken`).
2. **Batal Instan `pending_payment` sebelum `expires_at`:**
   - Transisi ke `status = 'cancelled'`, `payment_status = 'cancelled'`, `refund_status = null`, `cancelled_at = $nowSql`, `stock_restored_at = $restoredAt`.
   - Field `reason` opsional: jika dikosongkan/tidak dikirim memakai `'Dibatalkan oleh pelanggan sebelum pembayaran.'`; jika diisi non-kosong tetap wajib lolos sanitasi dan panjang `5..255` karakter UTF-8.
3. **Pengajuan Batal `processing` (`paid`):**
   - `reason` WAJIB ada setelah sanitasi dengan panjang `5..255` karakter UTF-8 (`422 VALIDATION_ERROR`).
   - Transisi ke `status = 'cancel_requested'`, `cancellation_reason = $cleanReason`, `cancellation_requested_at = $nowSql`, dan reset `cancellation_reviewed_by = null`, `cancellation_reviewed_at = null` (agar pengajuan ulang pasca-reject tercatat bersih).
4. **Penolakan Owner (`reject`):**
   - Guard ketat: `$locked['status'] === 'cancel_requested' && $locked['payment_status'] === 'paid'` (selain itu -> `409 INVALID_ORDER_STATUS_TRANSITION`).
   - Kembalikan `status = 'processing'`, pertahankan `cancellation_reason` dan `cancellation_requested_at` sebagai audit trail, catat `cancellation_reviewed_by = $ownerId`, `cancellation_reviewed_at = $nowSql`. Stok TIDAK diubah.
5. **Persetujuan Owner (`approve`):**
   - Guard ketat: `$locked['status'] === 'cancel_requested' && $locked['payment_status'] === 'paid'` (selain itu -> `409 INVALID_ORDER_STATUS_TRANSITION`).
   - Pulihkan stok via `OrderPaymentService::restoreLockedOrderStock($locked, $nowSql)` yang menjamin hanya menambah stok jika `stock_restored_at IS NULL` dan mengembalikan timestamp string final (`$locked['stock_restored_at'] ?? $nowSql`).
   - Transisi ke `status = 'cancelled'`, `cancelled_at = $locked['cancelled_at'] ?? $nowSql`, `refund_status = $locked['refund_status'] ?? 'pending'` (mencegah downgrade jika webhook refund tiba lebih dulu), `cancellation_reviewed_by = $ownerId`, `cancellation_reviewed_at = $nowSql`.
6. **Penyelesaian Refund (`PATCH .../refund`):**
   - Wajib JSON body `{ "refund_status": "completed" }` (`422 VALIDATION_ERROR` jika field tidak sama dengan `'completed'`).
   - Guard ketat: jika `$locked['status'] !== 'cancelled' || $locked['payment_status'] !== 'paid'` -> `409 INVALID_ORDER_STATUS_TRANSITION`. Jika `$locked['refund_status'] === 'completed'` -> `409 REFUND_ALREADY_COMPLETED`. Jika `$locked['refund_status'] !== 'pending'` -> `409 INVALID_ORDER_STATUS_TRANSITION`.
7. **Listing `GET /api/v1/admin/owner/cancellations` (`tab`):**
   - Default `tab = 'pending'`; nilai yang diizinkan: `'pending'`, `'approved_refund_pending'`, `'refund_completed'`, `'all'`.
   - Predikat SQL eksplisit:
     - `pending`: `o.status = 'cancel_requested'`
     - `approved_refund_pending`: `o.status = 'cancelled' AND o.payment_status = 'paid' AND o.refund_status = 'pending'`
     - `refund_completed`: `o.status = 'cancelled' AND o.payment_status = 'paid' AND o.refund_status = 'completed'`
     - `all`: `(o.status = 'cancel_requested' OR (o.status = 'cancelled' AND o.payment_status = 'paid' AND o.refund_status IN ('pending', 'completed')))`
   - Seluruh item di-hydrate dengan `$customer` summary via `OrderQuerySupport::extractCustomerSummary($row)` sehingga `snap_token` & `snap_redirect_url` otomatis di-mask menjadi `null`.

## 3. Keamanan, Parser JSON, Sanitasi, & Anti-TOCTOU
- **RBAC Eksklusif `Owner` (`RULE-11`):** Ke-4 endpoint `/admin/owner/cancellations*` wajib memakai filter `['auth', 'role:owner', ...]`. `Staff` dan `Customer` wajib ditolak `403 FORBIDDEN`.
- **Anti-IDOR & Validasi Path ID:** `OrderTrackingController::cancel` menggunakan `parsePositiveId`; `AdminOwnerCancellationController` menggunakan `parsePositivePathId` -> `404 NOT_FOUND` untuk ID invalid (`0`, `-1`, `abc`). Customer lain menerima `404 ORDER_NOT_FOUND`.
- **Parser JSON:**
  - Tambah `parseOptionalJsonObjectBody(): array` di `ApiControllerSecurityTrait`: bila `trim($rawBody) === ''` kembalikan `[]`; bila non-kosong harus berupa JSON object (`$decoded instanceof stdClass`), jika bukan (`[]`, `"abc"`, `{bad`) lempar `400 BAD_REQUEST`.
  - Pakai `parseOptionalJsonObjectBody()` untuk `cancel`, `approve`, & `reject`.
  - Pakai `parseJsonObjectBody()` (wajib object non-kosong) untuk `PATCH .../refund`.
- **Sanitasi `reason` & Anti-TOCTOU:**
  - Di luar lock: parse JSON object, cek bila key `reason` ada dan bukan `null` serta bukan `string` -> `422`. Strip karakter kontrol `preg_replace('/[\x00-\x1F\x7F]/u', ' ', $raw)`, collapse whitespace `preg_replace('/\s+/u', ' ', ...)`, `trim()`. Bila hasil non-empty dan panjang `mb_strlen(..., 'UTF-8')` di luar `5..255` -> `422`.
  - Di dalam lock (`SELECT * FROM orders WHERE id = ? FOR UPDATE`): evaluasi status aktual order terlebih dulu. Jika status aktual `'processing'` dan `$cleanReason === ''`, rollback transaksi dan lempar `422 VALIDATION_ERROR` (mencegah TOCTOU bila order berubah status dari `pending_payment` menjadi `processing` tepat sebelum lock diperoleh).
- **Guard Status Tidak Bisa Dibatalkan Customer:**
  - Status selain `pending_payment` dan `processing` (mis. `cancel_requested`, `shipped`, `ready_for_pickup`, `completed`, `cancelled`) mengembalikan `409 ORDER_NOT_CANCELABLE`.

## 4. Kontrak `OrderDto` & `docs/api/openapi.json`
- **DTO & OpenAPI `#/components/schemas/Order`:** Tambah 2 properti opsional nullable:
  - `cancellation_reviewed_by`: `integer | null`
  - `cancellation_reviewed_at`: `string (date-time) | null`
- **Schema Request Baru:**
  - `CustomerCancelOrderRequest` (`reason` nullable string minLength 5 maxLength 255)
  - `OwnerRefundUpdateRequest` (`refund_status` required string enum `['completed']`)
- **5 Path Baru di `docs/api/openapi.json`:**
  - `/api/v1/orders/{id}/cancel` (POST)
  - `/api/v1/admin/owner/cancellations` (GET)
  - `/api/v1/admin/owner/cancellations/{id}/approve` (POST)
  - `/api/v1/admin/owner/cancellations/{id}/reject` (POST)
  - `/api/v1/admin/owner/cancellations/{id}/refund` (PATCH)
  - Lengkap dengan `Cache-Control: no-store`, `X-RateLimit-Limit/Remaining/Reset`, error codes (`ORDER_PAYMENT_EXPIRED`, `ORDER_NOT_CANCELABLE`, `INVALID_ORDER_STATUS_TRANSITION`, `REFUND_ALREADY_COMPLETED`), dan keamanan `BearerAuth`.

## 5. Blast Radius Berkas
- **Berkas Dimodifikasi:**
  - `backend/app/Traits/ApiControllerSecurityTrait.php` (`parseOptionalJsonObjectBody`)
  - `backend/app/DTO/OrderDto.php` (+ `cancellation_reviewed_by`, `cancellation_reviewed_at`)
  - `backend/app/Services/OrderPaymentService.php` (ekstrak `public function restoreLockedOrderStock(array $lockedOrder, string $nowSql): string`)
  - `backend/app/Services/Support/OrderQuerySupport.php` (`parseListQuery` parameter `$defaultTab = 'all'` + `extractCustomerSummary`)
  - `backend/app/Services/AdminOrderService.php` (pakai `OrderQuerySupport::extractCustomerSummary`)
  - `backend/app/Controllers/Api/V1/OrderTrackingController.php` (+ `cancel`)
  - `backend/app/Config/Services.php` (+ `orderCancellationService`)
  - `backend/app/Config/Routes.php` (+ 5 rute baru)
  - `docs/api/openapi.json`
- **Berkas Baru:**
  - `backend/app/Services/OrderCancellationService.php`
  - `backend/app/Controllers/Api/V1/AdminOwnerCancellationController.php`
  - `backend/tests/feature/OrderCancellationsAndRefundApiTest.php`

## 6. Matriks Test Strict TDD (`OrderCancellationsAndRefundApiTest.php`)
1. RBAC & Auth: Guest `401`; `Staff` & `Customer` -> `403` pada ke-4 rute `/admin/owner/cancellations*`; `Staff` & `Owner` -> `403` pada `POST /orders/{id}/cancel`; ID invalid (`0`, `abc`) -> `404`.
2. Anti-IDOR Customer: `Customer B` membatalkan order milik `Customer A` -> `404 ORDER_NOT_FOUND`.
3. Validasi JSON & Sanitasi: `cancel`/`approve`/`reject` terima `{}` dan body kosong `''`, tolak `[]`/`{bad` dengan `400`; `cancel` tolak `reason` non-string, `<5` char, `>255` char UTF-8, atau whitespace+control-chars saja dengan `422`; control chars distrip bersih sebelum tersimpan; `refund` tolak body kosong `400` dan nilai selain `'completed'` dengan `422`.
4. Batal Instan & Expiry: `pending_payment` belum expired -> `cancelled` + `payment_status='cancelled'` + `refund_status=null` + stok pulih 1x; `pending_payment` sudah lewat `expires_at` -> DB ter-update `payment_status='expired'` + alasan expired + stok pulih 1x, HTTP response `409 ORDER_PAYMENT_EXPIRED`.
5. Pengajuan Batal `processing` & Blokir Admin: `processing (paid)` tanpa alasan valid -> `422`; dengan alasan valid -> `cancel_requested` + `cancellation_requested_at` terisi, `AdminOrderService::updateOrderStatus` ditolak `409 ORDER_CANCELLATION_PENDING`.
6. Status Non-Cancelable & Transisi Owner: `cancel_requested`/`shipped`/`ready_for_pickup`/`completed`/`cancelled` ditolak `409 ORDER_NOT_CANCELABLE`; `approve` -> `cancelled` + stok pulih + `refund_status='pending'` + `reviewed_by/at`; `reject` -> `processing` + stok TIDAK bertambah + `reviewed_by/at` + `cancellation_reason` tersimpan; `customer` mengajukan ulang setelah reject -> berhasil menimpa `cancellation_reason` dan me-reset `reviewed_by/at` ke `null`.
7. Idempotency & Concurrency Guards: `approve` ulang -> `409`; `reject` ulang -> `409`; `refund` `pending -> completed` lalu ulang -> `409 REFUND_ALREADY_COMPLETED`; `refund` pada order `cancelled (unpaid/expired)` ditolak `409`; `approve` pada order yang `refund_status`-nya sudah `'completed'` (mis. webhook refund lebih dulu) tidak di-downgrade ke `'pending'`; pemanggilan ulang `restoreLockedOrderStock` saat `stock_restored_at` non-null tidak menambah stok dua kali.
8. Listing `GET /admin/owner/cancellations`: default tab `'pending'`, filter tab `'approved_refund_pending'`, `'refund_completed'`, `'all'` (tidak membocorkan order `auto-cancel`/`unpaid`), search `q` (`LIKE` escaping), `customer` summary terisi & `snap_token`/`snap_redirect_url` di-mask `null`.
