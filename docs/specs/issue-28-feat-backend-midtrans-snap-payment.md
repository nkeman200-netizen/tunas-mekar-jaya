# Tech Spec — Issue #28: Backend API Midtrans Snap Sandbox Token, Order Status, & Idempotent Sync (`E2-S5a`)

> *Diperbarui setelah Adversarial Plan Review (menyelesaikan seluruh 4 temuan CRITICAL, 6 MAJOR, dan 3 MINOR).*

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#28`
- **Branch Resmi:** `feature/issue-28-backend-midtrans-snap-payment`
- **Domain Modul:** `Payment` & `Orders` (`backend/app/Services/Payment/`, `backend/app/Services/OrderPaymentService.php`, `backend/app/Controllers/Api/V1/OrderPaymentController.php`)
- **Kondisi Eksisting Faktual:** Tabel `orders` dan `order_items` sudah tersedia (`CreateCartAndOrderTables.php`), `POST /api/v1/checkout` (`CheckoutController` + `CheckoutService`) membuat order `status = 'pending_payment'`, `payment_status = 'unpaid'`, `expires_at = UTC + 3600s` dengan `snap_token = null`. Belum ada kolom pelacak attempt Midtrans (`midtrans_order_id`, `payment_attempt`), dan belum ada endpoint detail order, penerbitan Snap Token, maupun sinkronisasi status pembayaran.
- **Hasil Akhir Terukur:**
  1. `GET /api/v1/orders/{id}` (`200 OK`) mengembalikan detail order terbaru (`data: OrderDto`) dan melakukan *lazy expiry recovery* atomik jika order `pending_payment` sudah melewati `expires_at` (tetap membalas `200 OK` dengan status terbaru `cancelled` / `expired` dan stok kembali).
  2. `POST /api/v1/orders/{id}/payment-token` (`200 OK`) menerbitkan Snap Token (`snap_token`, `snap_redirect_url`) dari Midtrans Snap Sandbox API secara idempoten dengan `expiry` tersinkron ke `expires_at` (`start_time` UTC, `unit: 'minute'`, maks 60 menit), serta mendukung penerbitan attempt baru (`{order_code}-R{n}`) khusus ketika order berstatus `payment_status = 'failed'` (*recovery Ubah Metode* `FR-17`). Respons: `{ status, message, data: OrderDto, meta: { reused: bool, midtrans_order_id: string, payment_attempt: int } }`.
  3. `POST /api/v1/orders/{id}/payment-status/sync` (`200 OK`) menyinkronkan status resmi server-side ke Midtrans Core API `GET /v2/{midtrans_order_id}/status`, menerapkan *Monotonic State Guard*, mencatat `payment_type` & `midtrans_transaction_id`, serta memulihkan stok secara atomik satu kali (`stock_restored_at IS NULL`) bila `expire`/`cancel`. Respons: `{ status, message, data: OrderDto, meta: { gateway_synced: bool } }`.

## 2. Matriks Otorisasi & Hak Akses (Policy Matrix)
| Endpoint | Guest | Customer (Pemilik) | Customer Lain | Staff / Owner | Filter CI4 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `GET /api/v1/orders/{id}` | `401` | `200` | `404` (Anti-IDOR) | `403` | `['auth', 'role:customer']` |
| `POST /api/v1/orders/{id}/payment-token` | `401` | `200` | `404` (Anti-IDOR) | `403` | `['auth', 'role:customer', 'ratelimit:30,60,order_payment_token']` |
| `POST /api/v1/orders/{id}/payment-status/sync` | `401` | `200` | `404` (Anti-IDOR) | `403` | `['auth', 'role:customer', 'ratelimit:30,60,order_payment_sync']` |

## 3. Batasan Bisnis & Integritas Data (Business Invariants)
1. **Zero Client-Trust, `item_details` 50-Char Limit, & `customer_details`:**
   - Payload Snap dibentuk **100% di backend** dari snapshot DB (`orders`, `order_items`, `users`).
   - Setiap nama item di `item_details[].name` dibersihkan whitespace-nya dan dipotong maksimal **50 karakter** (`mb_strimwidth(..., 0, 50, '...')`) sesuai batas keras API Midtrans.
   - `item_details` menyertakan seluruh item produk, biaya kirim (`shipping_cost > 0`), biaya kemasan protektif (`protective_packaging_fee > 0`), dan item diskon negatif (`-discount_amount` jika `discount_amount > 0`). Assert di server sebelum memanggil gateway bahwa `total_amount > 0` dan `SUM(item_details) === total_amount`.
   - `customer_details`: `first_name` dipotong maks 100 char; `email` wajib dari `users.email`; `phone` memakai `shipping_recipient_phone ?: users.phone` dan **hanya dikirim jika tidak kosong**.
2. **Idempotency Token, Retry *Ubah Metode* (`midtrans_order_id`), & Proteksi Race Double-Click:**
   - Migrasi `AddMidtransAttemptToOrders` menambah `midtrans_order_id VARCHAR(60) NULL` (indexed) & `payment_attempt INT UNSIGNED NOT NULL DEFAULT 0` pada tabel `orders`.
   - Saat order belum pernah punya token (`snap_token === null`) dan belum kedaluwarsa: `targetAttempt = 1`, `targetMidtransOrderId = $order['order_code']`.
   - Saat order berstatus `pending_payment` dan `payment_status === 'failed'` (hasil `deny`) serta `expires_at > now`: **dilarang** me-reuse token mati; sistem memakai `targetAttempt = currentAttempt + 1` dan `targetMidtransOrderId = "{$orderCode}-R{$targetAttempt}"`, lalu saat menyimpan token baru mereset `payment_status = 'unpaid'`.
   - Saat order `pending_payment`, `payment_status === 'unpaid'`, `snap_token !== null`, `snap_redirect_url !== null`, dan `expires_at > now`: kembalikan snapshot tersimpan (`meta.reused = true`) **tanpa memanggil Midtrans Snap**.
   - **Concurrency Guard Pasca-HTTP:** Panggilan HTTP Snap berjalan **di luar** transaksi DB. Ketika HTTP kembali, buka DB transaction + `SELECT ... FROM orders WHERE id = ? FOR UPDATE`:
     - Re-validasi `status === 'pending_payment'` & `expires_at > now` (lempar `409` jika sudah `cancelled` atau `paid`).
     - Jika request paralel lebih dulu menulis token untuk attempt tersebut (`snap_token !== null && payment_attempt >= $targetAttempt && payment_status !== 'failed'`), pertahankan token yang sudah tersimpan (`reused: true`) dan batalkan write-back ganda.
     - Jika Midtrans membalas error konflik duplicate `order_id` saat race paralel, baca ulang baris `orders` di DB; jika `snap_token` baru saja terisi untuk attempt itu, kembalikan `reused: true`.
3. **Sinkronisasi Timezone UTC & Expiry 1 Jam (`RULE-6`, `DEC-18`):**
   - Seluruh kolom `DATETIME` di DB diparsing menggunakan **`DateTimeZone('UTC')`**.
   - `start_time` pada Snap `expiry` menggunakan `$nowUtc->format('Y-m-d H:i:s O')` (`+0000`), `unit: 'minute'`, `duration: max(1, min(60, (int) ceil(($expiresTs - $nowTs) / 60)))`.
   - Jika `expires_at <= now` saat dipanggil: jalankan *lazy expiry recovery* atomik lalu lempar `409 ORDER_PAYMENT_EXPIRED` pada `payment-token`, atau kembalikan `200 OK` snapshot `cancelled/expired` pada `GET /orders/{id}`.
4. **Monotonic State Guard, Status Mapping, & Late Payment Safety (`applyGatewayTransactionStatus`):**
   - Panggilan HTTP `getTransactionStatus($midtransOrderId)` dilakukan di luar `FOR UPDATE`.
   - Abaikan payload jika membawa `order_id` dari attempt lama yang tidak cocok dengan `$order['midtrans_order_id'] ?? $order['order_code']` (kecuali bila `settlement`/`capture(accept)` datang untuk order lama — tangani aman via monotonic guard).
   - **Monotonic State Guard** di dalam `FOR UPDATE`:
     - Jika order sudah `processing`, `shipped`, `ready_for_pickup`, `completed`, atau `payment_status === 'paid'`:
       - `pending`, `deny`, `expire`, `cancel`, `capture(challenge)`, `404` -> **no-op** (kembalikan snapshot saat ini, tidak menurunkan status maupun mengembalikan stok).
       - `settlement` / `capture(accept|null)` -> **no-op** idempoten.
       - `refund` / `partial_refund` -> set `refund_status = 'completed'` (atau catat log untuk partial) tanpa mengubah `status` ke `pending_payment` & tanpa restore stok.
     - Jika order sudah `cancelled`:
       - `pending`, `deny`, `expire`, `cancel`, `404` -> **no-op** (jangan pulihkan stok lagi karena `stock_restored_at IS NOT NULL`).
       - `settlement` / `capture(accept|null)` (**Late Payment** setelah window 60 detik): **jangan** pindahkan ke `processing` tanpa stok; pertahankan `status = 'cancelled'`, catat `payment_status = 'paid'`, `paid_at`, `midtrans_transaction_id`, `payment_type`, set `refund_status = 'pending'`, dan tulis `log_message('critical', ...)`.
     - Jika order masih `pending_payment`:
       - `settlement` atau (`capture` + `fraud_status` = `'accept'`/`null`/`''`) -> `status = 'processing'`, `payment_status = 'paid'`, `paid_at = now`.
       - `pending` atau (`capture` + `fraud_status === 'challenge'`) -> `status = 'pending_payment'`, `payment_status = 'unpaid'` (termasuk mengembalikan `'failed' -> 'unpaid'` untuk attempt aktif baru).
       - `deny` atau (`capture`/`settlement` + `fraud_status === 'deny'`) -> jika `expires_at > now`, set `payment_status = 'failed'` & pertahankan `status = 'pending_payment'` (**stok tetap dikunci** agar tombol *Ubah Metode* berfungsi); jika `expires_at <= now`, langsung transisi ke `cancelled` / `expired` + pulihkan stok.
       - `expire` -> `status = 'cancelled'`, `payment_status = 'expired'`, `cancelled_at = now`, pulihkan stok atomik (`ORDER BY id ASC FOR UPDATE` + `stock_restored_at IS NULL`).
       - `cancel` -> `status = 'cancelled'`, `payment_status = 'cancelled'`, `cancelled_at = now`, pulihkan stok atomik.
       - Status tak dikenal (`authorize`, dll.) -> no-op aman + log warning.
   - Jika `getTransactionStatus` menerima HTTP `404` (user belum memilih metode di halaman Snap): lakukan cek `expires_at <= now` (auto-expire bila lewat), lalu kembalikan `200 OK` dengan `meta.gateway_synced = false`.
5. **Security & Response Headers:** Seluruh respons `OrderPaymentController` wajib memanggil `$this->applyNoStoreHeaders(...)`. `MidtransHttpGateway` menerima `(?string $serverKey, ?bool $isProduction, ?string $snapBaseUrl, ?string $coreBaseUrl, ?CURLRequest $httpClient)`, fail-closed bila key kosong atau `'SB-Mid-server-REPLACE_ME'`, dan mengirim `Authorization: Basic base64_encode($serverKey . ':')`.

## 4. Peta Berkas Terdampak (Blast Radius)
- **Berkas Baru:**
  - `backend/app/Database/Migrations/2026-12-07-000012_AddMidtransAttemptToOrders.php`
  - `backend/app/Services/Payment/MidtransGatewayInterface.php`
  - `backend/app/Services/Payment/MidtransGatewayException.php`
  - `backend/app/Services/Payment/MidtransHttpGateway.php`
  - `backend/app/Services/OrderPaymentService.php`
  - `backend/app/Controllers/Api/V1/OrderPaymentController.php`
  - `backend/tests/_support/FakeMidtransGateway.php`
  - `backend/tests/unit/MidtransHttpGatewayTest.php`
  - `backend/tests/feature/OrderPaymentApiTest.php`
- **Berkas Eksisting Dimodifikasi:**
  - `backend/app/DTO/OrderDto.php`
  - `backend/app/Config/Routes.php`
  - `backend/app/Config/Services.php`
  - `docs/api/openapi.json`
  - `.agents/rules/ARCHITECTURE.md` (`ADR-2026-12-07-B`)
  - `ROADMAP.md` & `docs/epics/e2-s5-midtrans-payment-status.md`

## 5. Rencana Implementasi Bottom-Up (Strict TDD)
1. **Red Phase (`/tdd`):** Tulis `FakeMidtransGateway`, `MidtransHttpGatewayTest`, dan `OrderPaymentApiTest` (mencakup seluruh skenario otorisasi, anti-IDOR, idempotent token reuse, `payment_status = failed` -> `Ubah Metode` attempt `-R2` + reset ke `unpaid`, lazy expiry `GET /orders/{id}` & `409` di `payment-token`, sync `settlement`/`capture(accept/challenge/deny)`/`pending`/`deny`/`expire`/`cancel`/`refund`/`404`, monotonic state guard, late payment `refund_status = 'pending'`, item >50 char truncation, & no-store header). Jalankan PHPUnit -> pastikan gagal (**Red**).
2. **Green Phase (`/execute`):** Buat migrasi `AddMidtransAttemptToOrders`, implementasikan `MidtransGatewayInterface`, `MidtransGatewayException`, `MidtransHttpGateway`, `OrderPaymentService`, `OrderPaymentController`, update `OrderDto`, `Routes.php` (`orders/(:num)` dengan binding `/$1`), `Services.php`, dan `docs/api/openapi.json`. Jalankan `php spark migrate` (dev & test) lalu verifikasi `composer test` hijau 100%.
3. **Verifikasi & Adversarial Review (`/review`):** `php -l`, `composer test`, `php spark migrate`, 3 skrip OpenAPI (`api_linter.py`, `api_scorecard.py`, `breaking_change_detector.py`), `classify_blast_radius.py`, `MCP MySQL` verifikasi kolom baru, dan Adversarial Code Review 3-lensa.
