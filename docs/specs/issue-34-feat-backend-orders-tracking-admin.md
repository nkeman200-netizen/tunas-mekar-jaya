# Tech Spec — Issue #34: Backend API Pelacakan Pesanan Saya & Proses Pesanan Admin + Resi (`E2-S7a`)

> *Diperbarui setelah Adversarial Plan Review (menutup seluruh 3 CRITICAL C1–C3, 2 MAJOR M1–M2, & MINOR m1).*

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#34`
- **Branch Resmi:** `feature/issue-34-backend-orders-tracking-admin`
- **Domain Modul:** `Orders` (`OrderTrackingService`, `OrderTrackingController`, `AdminOrderService`, `AdminOrderController`, `OrderDto`)
- **Hasil Akhir Terukur:**
  1. `GET /api/v1/orders` — Daftar pesanan milik `Customer` memakai `respondPaginated()` + `applyNoStoreHeaders()` (`tab=all|unpaid|processing|in_delivery|completed|cancelled`, `page=1..100000`, `per_page=1..50`, `q` maks 100 char dengan escape `LIKE`), **lazy expiry dijalankan SEBELUM `COUNT(*)`/`SELECT`**, dan batch hydration `order_items` anti-N+1.
  2. `POST /api/v1/orders/{id}/confirm-received` — Konfirmasi *Pesanan Diterima* atomik (`shipped` / `ready_for_pickup` $\rightarrow$ `completed`) milik `Customer` (anti-IDOR `404`), menjaga `completed_at` (`$locked['completed_at'] ?? $nowSql`), dan membalas `409 INVALID_ORDER_STATUS_TRANSITION` bila status sudah berubah / bukan tahap terima.
  3. `POST /api/v1/orders/{id}/buy-again` — Mengisi ulang keranjang `Customer` dari `order_items` pesanan selesai sambil menyaring produk yang diarsipkan (*Soft Delete*, `RULE-12`), kategori/produk non-aktif, atau stok habis (`0`) maupun kapasitas keranjang mencapai `min(stock, 99)` dengan rumus aman `max(0, min($stock, 99) - $currentCartQty)`.
  4. `GET /api/v1/admin/orders`, `GET /api/v1/admin/orders/{id}`, `PATCH /api/v1/admin/orders/{id}/status` — Kelola pesanan masuk untuk `Staff` & `Owner` (`RULE-11`), lazy expiry pra-query, lengkap dengan data `customer` opsional pada `OrderDto`, validasi state machine (`expedition`: `processing` (`paid`) $\rightarrow$ `shipped` + wajib `tracking_number`; `pickup`: `processing` (`paid`) $\rightarrow$ `ready_for_pickup` $\rightarrow$ `completed`), & proteksi `cancel_requested`.

## 2. Matriks Otorisasi & Hak Akses (Policy Matrix)
| Endpoint | Guest | Customer (Pemilik) | Customer Lain | Staff / Owner | Filter CI4 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `GET /api/v1/orders` | `401` | `200` (`respondPaginated`) | - | `403` | `['auth', 'role:customer']` |
| `POST /api/v1/orders/{id}/confirm-received` | `401` | `200` / `409` | `404` (Anti-IDOR) | `403` | `['auth', 'role:customer', 'ratelimit:30,60,order_confirm']` |
| `POST /api/v1/orders/{id}/buy-again` | `401` | `200` / `409` | `404` (Anti-IDOR) | `403` | `['auth', 'role:customer', 'ratelimit:30,60,order_buy_again']` |
| `GET /api/v1/admin/orders` | `401` | `403` | `403` | `200` (`respondPaginated`) | `['auth', 'role:staff,owner']` |
| `GET /api/v1/admin/orders/{id}` | `401` | `403` | `403` | `200` / `404` | `['auth', 'role:staff,owner']` |
| `PATCH /api/v1/admin/orders/{id}/status` | `401` | `403` | `403` | `200` / `409` / `422` | `['auth', 'role:staff,owner', 'ratelimit:60,60,admin_order_status']` |

## 3. Batasan Bisnis & Integritas Data (Business Invariants)
1. **Validasi Query, Escape `LIKE`, & Pencarian `EXISTS` (`M2`):**
   - `tab`: whitelist (`all|unpaid|processing|in_delivery|completed|cancelled` untuk customer; tambah `cancel_requested` untuk admin) $\rightarrow$ `422 VALIDATION_ERROR` jika di luar daftar.
   - `page`: integer `1..100000` (default `1`), `per_page`: integer `1..50` (default `20`), `q`: string maks 100 char.
   - Wildcard `%`, `_`, & `likeEscapeChar` wajib di-escape sebelum `like(..., 'both', null, true)`.
   - Pencarian nama produk memakai `EXISTS (SELECT 1 FROM order_items oi WHERE oi.order_id = orders.id AND oi.product_name LIKE ...)` (bukan `JOIN order_items`) agar `COUNT(*)` dan `LIMIT` bebas duplikasi baris.
   - Seluruh endpoint order wajib memanggil `applyNoStoreHeaders()` untuk melindungi PII.
2. **Lazy Expiry Pra-Query (`C3`):**
   - Customer `GET /orders`: pindai `SELECT id FROM orders WHERE user_id = ? AND status = 'pending_payment' AND expires_at <= ? ORDER BY id ASC LIMIT 100` dan panggil `expireUnpaidOrderAtomically($id)` **sebelum** `COUNT(*)` & `SELECT`.
   - Admin `GET /admin/orders`: panggil `OrderAutoCancelService::cancelExpiredOrders(50)` **sebelum** `COUNT(*)` & `SELECT`.
   - Admin `GET /admin/orders/{id}`: jika `status === 'pending_payment'` & `expires_at <= UTC now`, panggil `expireUnpaidOrderAtomically($orderId)`.
3. **State Machine Admin & Customer Ketat (`M1`):**
   - Seluruh mutasi menggunakan `resetTransStatus()` + `transBegin()` + `SELECT ... FOR UPDATE` + cek `transStatus() === false`.
   - Admin `PATCH /admin/orders/{id}/status`:
     - Jika status saat ini `'cancel_requested'` $\rightarrow$ `409 ORDER_CANCELLATION_PENDING`.
     - Tolak `422 VALIDATION_ERROR` bila mengirim `tracking_number` (non-null/non-empty) untuk status target selain `'shipped'`.
     - `'shipped'`: hanya dari `'processing'` + `payment_status === 'paid'` + `fulfillment_method === 'expedition'`; wajib `tracking_number` trimmed `3..100` char (`^[A-Za-z0-9\-\/_ ]+$`); set `shipped_at = UTC now`.
     - `'ready_for_pickup'`: hanya dari `'processing'` + `payment_status === 'paid'` + `fulfillment_method === 'pickup'` (catatan: `orders` tidak punya kolom `ready_for_pickup_at`, perbarui `status` & `updated_at`).
     - `'completed'`: sah dari `'ready_for_pickup'` atau fallback admin dari `'shipped'`; **jangan** menimpa `tracking_number`, jaga `$locked['completed_at'] ?? $nowSql`.
     - Transisi lain (termasuk ubah resi saat sudah `shipped` atau race `confirm-received`) $\rightarrow$ `409 INVALID_ORDER_STATUS_TRANSITION`.
   - Customer `POST /orders/{id}/confirm-received`: sah hanya dari `'shipped'` atau `'ready_for_pickup'` $\rightarrow$ `'completed'`, jaga `completed_at`, selain itu `409 INVALID_ORDER_STATUS_TRANSITION`.
4. **Beli Lagi (*Soft Delete*, Kapasitas `min(stock, 99)`, & Mutex `uk_cart_items_user_product` — `C1` & `C2`):**
   - Wajib order milik user dengan `status === 'completed'` (`409 ORDER_NOT_COMPLETED` bila bukan).
   - Di dalam transaksi: kunci `SELECT id FROM users WHERE id = ? FOR UPDATE` sebagai mutex keranjang user, kunci `cart_items WHERE user_id = ? ORDER BY product_id ASC FOR UPDATE`, agregasi `order_items` per `product_id ASC`, kunci `products` + `categories` terurut `p.id ASC FOR UPDATE`, serta gunakan upsert aman (`ON DUPLICATE KEY UPDATE`).
   - Rumus kapasitas aman: `$maxAllowedInCart = min($stock, 99); $remainingCapacity = max(0, $maxAllowedInCart - $currentCartQty); $qtyToAdd = min($requestedQty, $remainingCapacity);`. Bila `product` archived/inactive/habis atau `$remainingCapacity === 0`, catat di `skipped_items`.
   - Jika 0 item masuk (`added_items === []`): lempar `409 BUY_AGAIN_UNAVAILABLE` dengan `errors` bertipe `array<string, string>` (map `"product_{$pid}" => $reasonMessage`) sesuai kontrak `ErrorResponse`.
   - Jika >= 1 item masuk: balas `200 OK` `{ added_items, skipped_items, cart }`.
5. **Kompatibilitas `OrderDto` & `OpenAPI` (`m1`):**
   - `OrderDto::fromRows(array $order, array $items, ?array $customer = null)` menambah field opsional nullable `customer` (JANGAN masuk `OrderDto.required` di `openapi.json` -> `0 Breaking Changes`).
   - Tambah enum kode error baru ke `components.schemas.ErrorResponse.properties.code.enum`.

## 4. Peta Berkas Terdampak (Blast Radius)
- **Berkas Baru:**
  - `backend/app/Services/OrderTrackingService.php`
  - `backend/app/Services/AdminOrderService.php`
  - `backend/app/Controllers/Api/V1/OrderTrackingController.php`
  - `backend/app/Controllers/Api/V1/AdminOrderController.php`
  - `backend/tests/feature/CustomerAndAdminOrdersApiTest.php`
- **Berkas Eksisting Dimodifikasi:**
  - `backend/app/DTO/OrderDto.php`
  - `backend/app/Config/Services.php` & `Routes.php`
  - `docs/api/openapi.json`
  - `ROADMAP.md` & `docs/epics/e2-s7-orders-tracking-admin.md`
