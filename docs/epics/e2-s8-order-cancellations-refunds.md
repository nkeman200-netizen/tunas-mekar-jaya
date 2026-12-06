---
epic_name: "E2-S8: Pembatalan Bertingkat & Pusat Persetujuan Refund (Owner)"
created_at: "2026-12-07"
status: "IN_PROGRESS"
milestone: "Epik 2 — Dapur Operasional & Mesin Transaksi Inti"
---

# Prasasti Epik E2-S8: Pembatalan Bertingkat & Pusat Persetujuan Refund (`Owner`)

- **Cakupan PRD:** `FR-20`, `FR-21`, `FR-24`, `RULE-5`, `RULE-7`, `RULE-8`, `RULE-11`
- **Prasyarat Terpenuhi:** `E2-S7` (#34 / PR #35 & #36 / PR #37)

## Daftar Sub-Tiket
1. - [x] **Fase 1 (`E2-S8a`):** Backend REST API Pembatalan Bertingkat & Pusat Persetujuan Refund Eksklusif `Owner` — **Status: Selesai (Issue #38)**
2. - [ ] **Fase 2 (`E2-S8b`):** Mobile Flutter (Depends: `E2-S8a`) — **Status: Dalam Persiapan / Backlog**

## Log Perjalanan & Handoff Antar-Fase
- **[2026-12-07] Mulai Fase 1 (`E2-S8a` / Issue #38):** Branch `feature/issue-38-backend-order-cancellations-refund` dibuka dari `main` (`1ddb7b5`).
- **[2026-12-07] Selesai Fase 1 (`E2-S8a` / Issue #38):** 5 endpoint pembatalan & refund (`POST /orders/{id}/cancel`, `GET /admin/owner/cancellations`, `POST .../approve`, `POST .../reject`, `PATCH .../refund`), helper idempoten `restoreLockedOrderStock`, `HttpRequestSupport`, `OrderDto` (`cancellation_reviewed_by/at`), serta `docs/api/openapi.json` (0 breaking changes). PHPUnit lulus `135/135` (`1600` assertions) setelah perbaikan temuan Adversarial Review. Siap dilanjutkan ke Fase 2 (`E2-S8b`).
