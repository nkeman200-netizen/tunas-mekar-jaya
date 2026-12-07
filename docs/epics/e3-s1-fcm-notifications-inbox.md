---
epic_name: "E3-S1: Push Notification Real-Time (FCM) & Kotak Masuk Notifikasi"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 3: Pengayaan Etalase, Eksplorasi Fitur & Rilis"
---

# EPIK E3-S1: Push Notification Real-Time (FCM) & Kotak Masuk Notifikasi

## 1. Latar Belakang & Nilai Bisnis
`Customer` maupun `Owner` perlu memperoleh pembaruan *real-time* saat status pembayaran Midtrans, pengiriman/siap ambil, serta pengajuan & persetujuan pembatalan/refund berubah (`FR-26`), disertai layar **Kotak Masuk Notifikasi (*Notification Inbox*)** yang tetap berfungsi penuh bahkan bila perangkat gagal menerima push di latar belakang.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Non-Blocking Post-Commit Dispatch:** Pencatatan Inbox (`notifications`) dan pengiriman FCM HTTP v1 (`FcmGatewayInterface`) dieksekusi setelah `transCommit()` order berhasil dan tidak boleh melempar kegagalan jaringan eksternal keluar dari transaksi bisnis utama.
2. **Ownership Re-Assignment & Token Hygiene:** Token perangkat disimpan dengan `token_hash` (`sha256` `UNIQUE`) sehingga aman dari batas panjang indeks MySQL dan otomatis berpindah kepemilikan bila akun lain login di perangkat fisik yang sama; token `UNREGISTERED`/`INVALID_ARGUMENT` dinonaktifkan (`is_active = 0`).
3. **Deduplikasi Event (`event_key`):** Kombinasi `UNIQUE (user_id, event_key)` mencegah duplikasi notifikasi bila Webhook Midtrans dan *sync* status tiba hampir bersamaan.
4. **Graceful Client Fallback:** Aplikasi Flutter tidak boleh crash bila `google-services.json` atau konfigurasi Firebase native belum dipasang saat build lokal/pengujian; sinkronisasi token dan polling/refresh Inbox tetap berjalan mulus.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E3-S1a`):** Backend API Device Token FCM, Notification Inbox, & Hook Post-Commit (`backend/`) — **Status: Selesai (Issue #43)**
- [x] **Fase 2 (`E3-S1b`):** Mobile Flutter Device Token Sync, AppBar Badge, Notification Inbox, & Deep-Link Navigasi (`mobile/`) — **Status: Selesai (Issue #45)**

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- **[2026-12-07] Inisiasi Epik (`E3-S1`):** Issue #43 diterbitkan untuk Fase 1 Backend (`E3-S1a`). Ditemukan di repositori bahwa `backend/writable/secrets/firebase-service-account.json` tersedia, sedangkan `mobile/android/app/google-services.json` belum ada; arsitektur Mobile akan memakai abstraksi `PushMessagingService` dengan *graceful fallback*.
- **[2026-12-07] Selesai Fase 1 (`E3-S1a` / Issue #43):** Migrasi `fcm_tokens` & `notifications`, `FcmGatewayInterface` (`FirebaseFcmHttpV1Gateway` + `NullFcmGateway` fail-closed + `FakeFcmGateway`), 6 endpoint REST API (`/device-tokens` & `/notifications*`), deduplikasi `INSERT IGNORE`, batas 10 token aktif, revokasi token saat mutasi keamanan sesi, hook post-commit non-blocking di 4 service order, & kontrak `docs/api/openapi.json` (`0 Errors`, `0 Breaking Changes`). Lulus `145/145` PHPUnit (`1712` assertions) dan Adversarial Code Review `CLEAN`. Siap masuk Fase 2 (`E3-S1b`).
- **[2026-12-07] Selesai Fase 2 (`E3-S1b` / Issue #45):** Abstraksi `PushTokenProvider` (`NoopPushTokenProvider` + `DeviceTokenSyncCoordinator` non-blocking `[ADR-2026-12-07-G]`), `UnreadNotificationsCubit` (badge `99+`, sequence guard, cooldown resume 15 detik), `NotificationsInboxCubit` & `NotificationsInboxPage` (5 UI states, filter chip `Semua`/`Belum Dibaca`, `Tandai Semua`, paginasi + deduplikasi), `resolveNotificationTargetRoute()` role-scoped deep-link whitelist (`Customer`/`Staff`/`Owner`), AppBar badge pada `CustomerShellPage` & `AdminShellPage`, serta routing `/notifications`. Lulus `flutter analyze` (`0 issues`), `flutter test` (`289/289` tests termasuk Golden PNG `402×874`), Tier 3 APK build, dan Adversarial Code Review `CLEAN`. **Epik E3-S1 tuntas.**
