---
epic_name: "E2-S5: Pembayaran Midtrans Snap Sandbox & Layar Status"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 2 — Dapur Operasional & Mesin Transaksi Inti"
---

# Prasasti Epik E2-S5: Pembayaran Midtrans Snap Sandbox & Layar Status

- **Cakupan PRD:** `FR-16`, `FR-17`, `RULE-2`, `RULE-5`, `RULE-6`, `DEC-2`, `DEC-12`, `DEC-18`
- **Prasyarat Terpenuhi:** `E2-S4` (`E2-S4a` Issue #24 & `E2-S4b` Issue #26)

## Daftar Sub-Tiket
1. - [x] **Fase 1 (`E2-S5a`):** Backend REST API Midtrans Snap Sandbox Token, Order Status, & Idempotent Sync — **Status: Selesai (Issue #28)**
   - Abstraksi `MidtransGatewayInterface` + `MidtransHttpGateway` (`POST /snap/v1/transactions` & `GET /v2/{order_id}/status`), `OrderPaymentService` (idempotency token, sinkronisasi expiry 1 jam, lazy expiry stock recovery, serta transisi status transaksi yang siap dipakai ulang oleh Webhook `E2-S6`), `OrderPaymentController`, & pembaruan kontrak `docs/api/openapi.json`.
2. - [x] **Fase 2 (`E2-S5b`):** Mobile Flutter (Depends: `E2-S5a`) — **Status: Selesai (Issue #30)**
   - Integrasi tampilan Midtrans Snap di Flutter pasca-checkout tanpa layar pilih metode ganda, layar *Menunggu Pembayaran* (*countdown timer* 1 jam sinkron `expires_at` + tombol *Bayar / Ubah Metode*), layar *Pembayaran Berhasil*, serta layar *Pembayaran Gagal* dengan tombol pemulihan *Ubah Metode* tanpa mengulang checkout.

## Log Perjalanan & Handoff Antar-Fase
- **[2026-12-07] Mulai Fase 1 (`E2-S5a` / Issue #28):** Branch `feature/issue-28-backend-midtrans-snap-payment` dibuka dari `main` (`dd48710`).
- **[2026-12-07] Handoff Fase 1 (`E2-S5a` / Issue #28):** Seluruh gate backend lulus (`php -l` 0 error, PHPUnit `116 tests / 1264 assertions PASS`, `php spark migrate` OK, `api_linter.py` 0 Errors `89.0/100`, `breaking_change_detector.py` 0 Breaking Changes, `Total refs: 309 / Broken refs: 0`, dan Adversarial Code Review `PASS (0 DETERMINISTIC)` pasca perbaikan D1-D5 & 2 DECISION). Siap lanjut ke **`E2-S5b` (Mobile Flutter Midtrans Snap & 3 Layar Status)**.
- **[2026-12-07] Mulai Fase 2 (`E2-S5b` / Issue #30):** Branch `feature/issue-30-mobile-midtrans-snap-payment` dibuka dari `main` (`ce03465`).
- **[2026-12-07] Handoff Fase 2 (`E2-S5b` / Issue #30):** Integrasi In-App Midtrans Snap (`webview_flutter`), deep-link e-wallet aman (`AndroidManifest` queries + `launchPaymentDeepLink`), countdown `60:00` deterministik (`tabularFigures()`), & recovery loop `Ubah Metode` lulus `flutter analyze` (`0 issues`), `241/241` `flutter test` (termasuk 3 Golden PNG `402×874`), `flutter build apk --debug`, & Adversarial Code Review `PASS (0 DETERMINISTIC)`. Epik `E2-S5` tuntas 100% — siap lanjut ke **`E2-S6` (Webhook Midtrans & Auto-Cancel 1 Jam)**!
