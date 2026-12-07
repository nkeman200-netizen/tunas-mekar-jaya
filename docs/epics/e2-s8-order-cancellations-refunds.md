---
epic_name: "E2-S8: Pembatalan Bertingkat & Pusat Persetujuan Refund (Owner)"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 2 — Dapur Operasional & Mesin Transaksi Inti"
---

# Prasasti Epik E2-S8: Pembatalan Bertingkat & Pusat Persetujuan Refund (`Owner`)

- **Cakupan PRD:** `FR-20`, `FR-21`, `FR-24`, `RULE-5`, `RULE-7`, `RULE-8`, `RULE-11`
- **Prasyarat Terpenuhi:** `E2-S7` (#34 / PR #35 & #36 / PR #37)

## Daftar Sub-Tiket
1. - [x] **Fase 1 (`E2-S8a`):** Backend REST API Pembatalan Bertingkat & Pusat Persetujuan Refund Eksklusif `Owner` — **Status: Selesai (Issue #38)**
2. - [x] **Fase 2 (`E2-S8b`):** Mobile Flutter (Depends: `E2-S8a`) — **Status: Selesai (Issue #41)**

## Log Perjalanan & Handoff Antar-Fase
- **[2026-12-07] Mulai Fase 1 (`E2-S8a` / Issue #38):** Branch `feature/issue-38-backend-order-cancellations-refund` dibuka dari `main` (`1ddb7b5`).
- **[2026-12-07] Selesai Fase 1 (`E2-S8a` / Issue #38):** 5 endpoint pembatalan & refund (`POST /orders/{id}/cancel`, `GET /admin/owner/cancellations`, `POST .../approve`, `POST .../reject`, `PATCH .../refund`), helper idempoten `restoreLockedOrderStock`, `HttpRequestSupport`, `OrderDto` (`cancellation_reviewed_by/at`), serta `docs/api/openapi.json` (0 breaking changes). PHPUnit lulus `135/135` (`1600` assertions) setelah perbaikan temuan Adversarial Review. Siap dilanjutkan ke Fase 2 (`E2-S8b`).
- **[2026-12-07] Mulai Fase 2 (`E2-S8b` / Issue #41):** Branch `feature/issue-41-mobile-order-cancellations-refund` dibuka dari `main` (`658c629`).
- **[2026-12-07] Selesai Fase 2 (`E2-S8b` / Issue #41):** Pembatalan instan & pengajuan batal ber-alasan (`5..255` UTF-8 runes) di `CustomerOrdersPage` & `CustomerOrderDetailPage`, sinkronisasi `409 ORDER_PAYMENT_EXPIRED`, status & riwayat peninjauan `Owner`, serta layar Pusat Persetujuan Batal & Refund eksklusif `Owner` (`OwnerCancellationsPage`) lengkap dengan race-guard `seq`/`originTab`. Seluruh Epik 2 (`E2-S1`–`E2-S8`) tuntas.
