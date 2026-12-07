# [TECH SPEC] [FEAT] Issue #43: Backend API Device Token FCM, Push Notification Real-Time, & Kotak Masuk Notifikasi (`E3-S1a`)
- **Target GitHub Issue:** `#43`
- **Branch Terkait:** `feature/issue-43-backend-fcm-notifications-inbox`
- **Traceability (`PRD.md`):** `[Covers: FR-26, RULE-11]`
- **Arsip Permanen:** `docs/specs/issue-43-feat-backend-fcm-notifications-inbox.md`

---

## 1. Ringkasan Eksekutif & Kontrak Arsitektur
Tiket ini membangun fondasi **Push Notification Firebase Cloud Messaging (FCM HTTP v1)** dan **Kotak Masuk Notifikasi (*Notification Inbox*)** di Backend CodeIgniter 4:
1. **Penyimpanan & Hygiene Device Token (`fcm_tokens`):**
   - Upsert atomik memakai `INSERT ... ON DUPLICATE KEY UPDATE` berdasarkan `token_hash` (`sha256`, `UNIQUE`) untuk mencegah error `1062` saat double-submit paralel.
   - Mendukung *ownership re-assignment* saat akun berpindah di perangkat fisik yang sama, sekaligus membatasi maksimal **10 token aktif per `user_id`** (bila melebihi kuota, token aktif terlama otomatis dinonaktifkan agar bebas Fan-Out DoS).
   - Validasi ketat: panjang token `32..512` karakter, tanpa whitespace/control character (`/^\S{32,512}$/`).
   - Pencabutan otomatis (`is_active = 0`) seluruh token user saat akun dinonaktifkan (`AdminStaffService`), ganti/reset kata sandi (`AuthService`/`PasswordResetService`), maupun deteksi *Refresh Token Reuse*.
2. **Kotak Masuk Notifikasi (`notifications`):**
   - Menyimpan riwayat notifikasi per user dengan semua timestamp `DATETIME` **UTC** dan batas panjang aman `mb_strimwidth` (`title <= 150`, `body <= 500`).
   - Indeks unik `UNIQUE (user_id, event_key)` disertai `INSERT IGNORE` (atau penanganan `1062` per penerima) di `NotificationService`: **push FCM hanya dikirim apabila baris Inbox baru benar-benar tersisip (`affectedRows === 1`)**, menjamin *strict idempotency* anti-duplikasi push.
3. **Gateway FCM HTTP v1 (`FcmGatewayInterface`):**
   - `FirebaseFcmHttpV1Gateway`: menandatangani OAuth2 Service Account JWT (`RS256` via `openssl_sign`) dari `FCM_CREDENTIALS_PATH` (terverifikasi berada di luar `public/`), melakukan pertukaran token **hardcoded** ke `https://oauth2.googleapis.com/token` (anti-SSRF) dengan `connect_timeout = 2.0` detik & `timeout = 4.0` detik, cache token ~50 menit + *1x invalidation & retry* bila mendapat `401 UNAUTHENTICATED`, lalu POST ke FCM HTTP v1 API. Seluruh value pada `message.data` wajib di-cast menjadi `string`. Token dengan error permanen (`UNREGISTERED` / `INVALID_ARGUMENT`) otomatis dinonaktifkan (`is_active = 0`). Token FCM, access token, dan private key wajib disanitasi dari log/exception.
   - `Services::fcmGateway()`: mengikuti pola *fail-closed* `Services::otpMailer()` — membaca `FCM_DRIVER` (`firebase` default di non-testing; di `ENVIRONMENT === 'testing'` fallback ke `NullFcmGateway` saat `FCM_DRIVER` kosong/`null`; di `production` melarang `FCM_DRIVER=null` atau nilai tak dikenal).
   - `FakeFcmGateway` (`tests/_support/`): fake deterministik untuk PHPUnit tanpa HTTP keluar.
4. **Hook Non-Blocking Post-Commit Eksplisit:** Seluruh dispatch notifikasi dipanggil **tepat setelah `transCommit()` berhasil** (di luar semua `FOR UPDATE` lock) dan dibungkus `try/catch` agar error FCM **tidak pernah** mengubah atau menggagalkan transaksi order, HTTP response `200`/`409`, Webhook Midtrans, maupun CLI auto-cancel.

---

## 2. Skema Migrasi MySQL & ERD (`2026-12-07-000013_CreateNotificationsAndFcmTokensTables.php`)

```mermaid
erDiagram
    users ||--o{ fcm_tokens : "memiliki (max 10 aktif)"
    users ||--o{ notifications : "menerima"
    orders ||--o{ notifications : "merujuk (SET NULL)"

    fcm_tokens {
        bigint id PK
        bigint user_id FK
        char_64 token_hash UK
        varchar_512 token
        enum platform
        varchar_100 device_name
        tinyint is_active
        datetime last_seen_at
        datetime created_at
        datetime updated_at
    }

    notifications {
        bigint id PK
        bigint user_id FK
        bigint order_id FK
        varchar_120 event_key
        varchar_50 type
        varchar_150 title
        varchar_500 body
        text data_json
        tinyint is_read
        datetime read_at
        datetime created_at
        datetime updated_at
    }
```

- Seluruh kolom `DATETIME` disimpan dan dibaca dalam **UTC** (`gmdate` / `DateTimeZone('UTC')`).
- Indeks `fcm_tokens`: `UNIQUE (token_hash)`, `INDEX idx_fcm_tokens_user_active_seen (user_id, is_active, last_seen_at)`.
- Indeks `notifications`: `UNIQUE KEY uniq_notifications_user_event (user_id, event_key)`, `INDEX idx_notifications_user_read_id (user_id, is_read, id)`, `INDEX idx_notifications_order_id (order_id)`.

---

## 3. Spesifikasi Endpoint REST API (`/api/v1/*`) & DTO

Seluruh endpoint memakai `applyNoStoreHeaders()` dan validasi JSON `HttpRequestSupport::decodeJsonObjectBody()`.

| Method & Path | Filter & Rate Limit | Request / Query | Response Sukses |
| :--- | :--- | :--- | :--- |
| `POST /api/v1/device-tokens` | `['auth', 'ratelimit:30,60,device_token_write']` | `{ token: string (32..512, non-whitespace), platform?: android\|ios\|web\|other, device_name?: string(<=100) }` | `200 OK`: `{ id, platform, device_name, is_active, last_seen_at }` *(tidak pernah mengembalikan token mentah/masked)* |
| `DELETE /api/v1/device-tokens` | `['auth', 'ratelimit:30,60,device_token_write']` | `{ token: string (32..512, non-whitespace) }` | `200 OK`: `{ deactivated: bool }` *(hanya milik `$authUserId`)* |
| `GET /api/v1/notifications` | `['auth', 'ratelimit:60,60,notifications_list']` | `page` (default 1), `per_page` (1..50, default 20), `unread_only` (`0\|1\|true\|false`) | `200 OK` (`respondPaginated()`): `data: NotificationDto[]`, `meta: { page, perPage, total, totalPages }` |
| `GET /api/v1/notifications/unread-count` | `['auth', 'ratelimit:60,60,notifications_list']` | — | `200 OK`: `{ unread_count: int }` |
| `PATCH /api/v1/notifications/{id}/read` | `['auth', 'ratelimit:60,60,notifications_write']` | Path `{id}` positif (`<=0` -> `404`) | `200 OK`: `{ notification: NotificationDto, unread_count: int }` (`404` jika tidak ada/milik user lain) |
| `PATCH /api/v1/notifications/read-all` | `['auth', 'ratelimit:30,60,notifications_write']` | — | `200 OK`: `{ updated_count: int, unread_count: 0 }` |

- **`NotificationDto`:** `{ id, order_id, type, title, body, data: { order_id?, order_code?, status?, deep_link? } | null, is_read: bool, read_at: ISO8601 UTC | null, created_at: ISO8601 UTC }`.

---

## 4. Matriks Event Trigger Notifikasi (Post-Commit Eksplisit)

| Event Type | Titik Hook Post-Commit Exact | Penerima | Format `event_key` Deterministik |
| :--- | :--- | :--- | :--- |
| `payment_paid` | `OrderPaymentService::applyGatewayTransactionStatus()` (hanya jika `beforeStatus==='pending_payment'` menjadi `'processing'`, setelah `transCommit()`) | `order.user_id` | `order:{id}:payment_paid` |
| `payment_failed` | `OrderPaymentService::applyGatewayTransactionStatus()` (cabang `deny` non-expired bila berubah ke `payment_status='failed'`, setelah `transCommit()`) | `order.user_id` | `order:{id}:payment_failed:{max(1, payment_attempt)}` |
| `late_payment_refund_pending` | `OrderPaymentService::applyGatewayTransactionStatus()` (cabang `cancelled` + `isSuccessPayload`, bila sebelumnya `payment_status !== 'paid'`, setelah `transCommit()`) | `order.user_id` | `order:{id}:late_payment_refund_pending` |
| `order_expired` | 1) `OrderPaymentService::expireUnpaidOrderWithOutcome()` (`$expiredNow === true` pasca commit)<br>2) `OrderPaymentService::createOrGetSnapToken()` (pasca commit, **sebelum** throw `409 ORDER_PAYMENT_EXPIRED`)<br>3) `OrderCancellationService::cancelCustomerOrder()` (pasca `commitOrThrow()`, **sebelum** throw `409 ORDER_PAYMENT_EXPIRED`)<br>4) `OrderPaymentService::applyGatewayTransactionStatus()` (cabang `expire`/`deny+expired` pasca commit) | `order.user_id` | `order:{id}:order_expired` |
| `order_cancelled` | 1) `OrderPaymentService::applyGatewayTransactionStatus()` (cabang `cancel` pasca commit)<br>2) `OrderCancellationService::cancelCustomerOrder()` (batal instan `pending_payment` pasca `commitOrThrow()`) | `order.user_id` | `order:{id}:order_cancelled` |
| `order_shipped` | `AdminOrderService::updateOrderStatus()` (`target === 'shipped'` pasca `transCommit()`) | `order.user_id` | `order:{id}:order_shipped` |
| `order_ready_for_pickup` | `AdminOrderService::updateOrderStatus()` (`target === 'ready_for_pickup'` pasca `transCommit()`) | `order.user_id` | `order:{id}:order_ready_for_pickup` |
| `order_completed` | 1) `AdminOrderService::updateOrderStatus()` (`target === 'completed'` pasca `transCommit()`)<br>2) `OrderTrackingService::confirmReceived()` (pasca `transCommit()`) | `order.user_id` | `order:{id}:order_completed` |
| `cancellation_requested` | `OrderCancellationService::cancelCustomerOrder()` (`processing -> cancel_requested` pasca `commitOrThrow()`) | Semua `Owner` aktif (`role='owner' AND is_active=1`) | `order:{id}:cancel_req:{gmdate('YmdHis', strtotime($requestedAt))}` |
| `cancellation_approved` | `OrderCancellationService::approveCancellation()` (pasca `runOwnerOrderTransition()` commit) | `order.user_id` | `order:{id}:cancel_approved` |
| `cancellation_rejected` | `OrderCancellationService::rejectCancellation()` (pasca `runOwnerOrderTransition()` commit) | `order.user_id` | `order:{id}:cancel_rejected:{gmdate('YmdHis', strtotime($reviewedAt))}` |
| `refund_completed` | 1) `OrderCancellationService::updateRefundStatus()` (pasca commit)<br>2) `OrderPaymentService::applyGatewayTransactionStatus()` (cabang `refund` hanya bila `beforeRefundStatus !== 'completed'` pasca commit) | `order.user_id` | `order:{id}:refund_completed` |

---

## 5. Blast Radius Berkas
- **Berkas Baru:**
  - `backend/app/Database/Migrations/2026-12-07-000013_CreateNotificationsAndFcmTokensTables.php`
  - `backend/app/DTO/NotificationDto.php`
  - `backend/app/Models/FcmTokenModel.php`
  - `backend/app/Models/NotificationModel.php`
  - `backend/app/Services/Notification/FcmGatewayInterface.php`
  - `backend/app/Services/Notification/FcmGatewayException.php`
  - `backend/app/Services/Notification/NullFcmGateway.php`
  - `backend/app/Services/Notification/FirebaseFcmHttpV1Gateway.php`
  - `backend/app/Services/Notification/NotificationService.php`
  - `backend/app/Controllers/Api/V1/DeviceTokenController.php`
  - `backend/app/Controllers/Api/V1/NotificationController.php`
  - `backend/tests/_support/FakeFcmGateway.php`
  - `backend/tests/unit/NotificationAndFcmGatewayTest.php`
  - `backend/tests/feature/NotificationsAndDeviceTokensApiTest.php`
- **Berkas Eksisting Dimodifikasi (Backward-Compatible Constructors):**
  - `backend/app/Config/Services.php` (+ `fcmGateway`, `notificationService`)
  - `backend/app/Config/Routes.php` (+ 6 rute baru)
  - `backend/app/Services/OrderPaymentService.php` (`?NotificationService $notificationService = null` **di parameter akhir** + hook post-commit)
  - `backend/app/Services/AdminOrderService.php` (`?NotificationService $notificationService = null` **di parameter akhir** + hook post-commit)
  - `backend/app/Services/OrderTrackingService.php` (`?NotificationService $notificationService = null` **di parameter akhir** + hook post-commit)
  - `backend/app/Services/OrderCancellationService.php` (`?NotificationService $notificationService = null` **di parameter akhir** + hook post-commit)
  - `backend/app/Services/AuthService.php`, `backend/app/Services/PasswordResetService.php`, & `backend/app/Services/AdminStaffService.php` (cabut `fcm_tokens` saat `REFRESH_TOKEN_REUSED`, `changePassword`, `resetPassword`, & `staff is_active=0`/`password changed`; penonaktifan manual saat logout lewat `DELETE /api/v1/device-tokens`)
  - `backend/.env.example` (+ dokumentasi `FCM_DRIVER`)
  - `backend/tests/_support/AuthTestFixtureTrait.php` (+ isolasi env `FCM_DRIVER = 'null'`)
  - `docs/api/openapi.json`
