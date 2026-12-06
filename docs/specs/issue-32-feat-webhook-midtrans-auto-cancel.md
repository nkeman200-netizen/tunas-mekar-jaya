# Tech Spec — Issue #32: Otomasi `System` Webhook Midtrans SHA-512 & Auto-Cancel 1 Jam (`E2-S6`)

> *Diperbarui setelah Adversarial Plan Review (menutup seluruh 4 CRITICAL, 5 MAJOR, dan 3 MINOR).*

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#32`
- **Branch Resmi:** `feature/issue-32-webhook-midtrans-auto-cancel`
- **Domain Modul:** `Payment` & `Orders` (`MidtransWebhookController`, `MidtransWebhookService`, `OrderAutoCancelService`, `OrderPaymentService`, `RateLimitFilter`, `app/Commands/AutoCancelExpiredOrders.php`)
- **Kondisi Eksisting Faktual:** `OrderPaymentService` (`E2-S5a`) sudah menyediakan `applyGatewayTransactionStatus` dan `expireUnpaidOrderAtomically`, namun `expireUnpaidOrderAtomically` belum mendukung injeksi `$nowUtc` / output `expired_now`, guard `refund` attempt lama pada `applyGatewayTransactionStatus` masih membiarkan refund dari attempt lama menimpa transaksi aktif `-R2`, `RateLimitFilter` global membatasi `/api/*` di `60/60`, dan belum ada endpoint Webhook Midtrans maupun perintah CLI *Auto-Cancel*.
- **Hasil Akhir Terukur:**
  1. `POST /api/v1/webhooks/midtrans` (`security: []`, bucket khusus `ratelimit:120,60,midtrans_webhook`) memverifikasi SHA-512 `signature_key` (`hash_equals`), mencari order lewat **3-tahap lookup**, memvalidasi kecocokan nominal presisi sen, dan menjalankan transisi atomik idempoten via `OrderPaymentService::applyGatewayTransactionStatus`.
  2. `OrderAutoCancelService::cancelExpiredOrders(int $limit = 100, ?DateTimeImmutable $nowUtc = null)` & Spark CLI `php spark orders:auto-cancel [--limit=100]` membatalkan pesanan kedaluwarsa (`expires_at <= UTC now`) dengan pelacakan akurat `scanned`, `cancelled` (`expired_now === true`), `skipped`, `failed`, & `errors`.

## 2. Matriks Otorisasi & Respons HTTP Webhook (`POST /api/v1/webhooks/midtrans`)
| Kondisi Skenario | Status HTTP | Error Code | Kebijakan Retry Midtrans |
| :--- | :---: | :--- | :--- |
| Transisi valid (`settlement`, `capture`, `pending`, `deny`, `expire`, `cancel`, `refund`) | `200 OK` | - | Hentikan retry |
| **Duplicate replay**, **notifikasi attempt lama diabaikan**, **late payment (`refund_status=pending`)**, atau **status tak dikenal (`authorize`)** | `200 OK` | - | Hentikan retry (idempoten) |
| Body bukan objek JSON valid | `400` | `BAD_REQUEST` | Malformed request |
| `signature_key` tidak cocok dengan `hash('sha512', order_id + status_code + raw_gross_amount + server_key)` | `401` | `INVALID_WEBHOOK_SIGNATURE` | Tolak spoofing |
| Field wajib hilang/invalid (`order_id`, `status_code`, `gross_amount`, `signature_key`, `transaction_status`), panjang `order_id > 100`, atau `gross_amount` tidak cocok regex `/^\d+(?:\.\d{1,2})?$/` / beda dengan `orders.total_amount` | `422` | `VALIDATION_ERROR` / `WEBHOOK_AMOUNT_MISMATCH` | Tolak payload invalid/spoofed |
| Order tidak ditemukan pasca 3-tahap lookup *(catatan demo: "Test Notification" Midtrans dengan `order_id` dummy akan menerima `404`)* | `404` | `ORDER_NOT_FOUND` | Tidak ditemukan |
| Bucket `midtrans_webhook` terlampaui (`>120/60s` per IP; catat konfigurasi `App::$proxyIPs` bila via ngrok/proxy) | `429` | `RATE_LIMIT_EXCEEDED` | Rate limit terisolasi |
| `MIDTRANS_SERVER_KEY` kosong / placeholder `'SB-Mid-server-REPLACE_ME'` atau kegagalan DB sementara | `503` / `500` | `WEBHOOK_UNCONFIGURED` / `INTERNAL_ERROR` | Fail-closed / retry aman |

## 3. Batasan Bisnis & Integritas Data (Business Invariants)
1. **Verifikasi Signature & Presisi Nominal (`CRITICAL-4`):**
   - Controller memakai `extractJsonObjectPayload()` (**bukan** `validatedJsonPayload()` yang men-trim string dan menghapus tipe non-string).
   - Validasi manual di `MidtransWebhookService`:
     - `order_id`, `status_code`, `signature_key`, `transaction_status` wajib non-empty `string` (**tanpa `trim()`** pada `order_id`, `status_code`, `gross_amount` sebelum hashing!). `order_id` dibatasi maksimal `100` karakter.
     - `gross_amount` boleh JSON `string` atau `int`/`float`: jika `string`, harus cocok `/^\d+(?:\.\d{1,2})?$/`; jika `int`/`float`, format aman dan tetap validasi presisi. Untuk hashing SHA-512: gunakan representasi string asli JSON body (bila JSON number tanpa pecahan, konversi aman ke string).
     - Bandingkan signature via `hash_equals($expectedHex, strtolower(trim($signatureKey)))`.
     - Bandingkan presisi sen integer: `normalizeToCents($rawGrossAmount) === ((int) $order['total_amount'] * 100)` (`gross_amount` string diparse manual tanpa float rounding error!).
   - Logging aman: hanya mencatat `order_id`, `transaction_status`, `status_code`, `gross_amount`, & `outcome`; **dilarang keras** mencatat `serverKey` maupun `signature_key`.
2. **Lookup 3-Tahap & Ketat Guard Attempt Lama (`CRITICAL-1`):**
   - Tahap 1: `WHERE midtrans_order_id = $orderId`
   - Tahap 2: `WHERE order_code = $orderId`
   - Tahap 3: Jika cocok `^(.+)-R([1-9]\d*)$`, cari `WHERE order_code = $baseOrderCode` dan **validasi** `(int) $attemptNum <= (int) $order['payment_attempt']`.
   - Di `OrderPaymentService::applyGatewayTransactionStatus`:
     - Untuk `$isRefundPayload`: **hanya** mutasi `refund_status = 'completed'` bila `$payloadOid === '' || $payloadOid === $activeMidtransOrderId` (cegah webhook refund dari attempt gagal `-R1` merusak transaksi aktif `-R2`).
     - Untuk `$isSuccessPayload` saat order sudah `$isFinalPaidState` dan `$payloadOid !== '' && $payloadOid !== $activeMidtransOrderId`: no-op pada status namun wajib tulis `log_message('critical', ...)` untuk audit potensi double payment lintas attempt.
3. **Bypass Global Rate Limit `60/60` pada Webhook (`CRITICAL-3`):**
   - Di `RateLimitFilter::before()`: ketika dipanggil global (`$arguments === null || $arguments === []`) untuk path `api/v1/webhooks/midtrans`, langsung `return null;` agar hanya bucket route `'ratelimit:120,60,midtrans_webhook'` yang berlaku.
4. **Auto-Cancel UTC Batch, Outcome Flag, & Error Isolation (`CRITICAL-2`, `MAJOR-1..3`, `MINOR-1`):**
   - `OrderPaymentService::expireUnpaidOrderAtomically(int $orderId, ?DateTimeImmutable $nowUtc = null): array` & `expireUnpaidOrderWithOutcome(int $orderId, ?DateTimeImmutable $nowUtc = null): array{order: array, expired_now: bool}` (konversi `$nowUtc` ke `UTC`!).
   - `OrderAutoCancelService::__construct(?OrderPaymentService $orderPaymentService = null, ?BaseConnection $db = null)` dengan `cancelExpiredOrders(int $limit = 100, ?DateTimeImmutable $nowUtc = null)`:
     - Scan `SELECT id FROM orders WHERE status = 'pending_payment' AND expires_at <= ? ORDER BY expires_at ASC, id ASC LIMIT ?` (selaras index `idx_orders_status_expires`).
     - Loop terisolasi `try/catch (Throwable)` per order agar kegagalan 1 order tetap melanjutkan batch; menghitung akurat `scanned`, `cancelled` (`expired_now === true`), `skipped` (`expired_now === false`), `failed`, & `errors`.
   - `AutoCancelExpiredOrders` CLI: validasi ketat `--limit` (`string` integer murni `1..500`, tolak `true`/non-angka), cetak ringkasan stdout, & kembalikan `EXIT_ERROR` (`1`) bila scan gagal atau `failed > 0`.
5. **Kontrak OpenAPI & Response Headers (`MAJOR-5`):**
   - `POST /api/v1/webhooks/midtrans` menggunakan `security: []`, `operationId: handleMidtransWebhook`, schema PascalCase (`MidtransWebhookRequest`), `applyNoStoreHeaders`, & `$ref` responses standar.

## 4. Peta Berkas Terdampak (Blast Radius)
- **Berkas Baru:**
  - `backend/app/Services/Payment/MidtransWebhookService.php`
  - `backend/app/Controllers/Api/V1/MidtransWebhookController.php`
  - `backend/app/Services/OrderAutoCancelService.php`
  - `backend/app/Commands/AutoCancelExpiredOrders.php`
  - `backend/tests/unit/MidtransWebhookAndAutoCancelUnitTest.php`
  - `backend/tests/feature/WebhookAndAutoCancelApiTest.php`
- **Berkas Eksisting Dimodifikasi:**
  - `backend/app/Services/OrderPaymentService.php` (`expireUnpaidOrderWithOutcome` + `$nowUtc` + ketat `refund`/double-payment guard attempt lama)
  - `backend/app/Filters/RateLimitFilter.php` (skip default `api_v1` bucket pada `api/v1/webhooks/midtrans`)
  - `backend/app/Config/Services.php` (`midtransWebhookService`, `orderAutoCancelService`)
  - `backend/app/Config/Routes.php` (`POST webhooks/midtrans`)
  - `docs/api/openapi.json`
  - `ROADMAP.md`
