# [TECH SPEC] [FEAT] Issue #57: Layar Laporan Ringkas Penjualan Eksklusif Owner (`E3-S4b`)
- **Target GitHub Issue:** #57 (`E3-S4b`, Fase 2/2 dari Epik `E3-S4` — `docs/epics/e3-s4-owner-sales-reports.md`)
- **Branch Terkait:** `feature/issue-57-mobile-owner-reports`
- **Traceability (`PRD.md`):** `[Covers: FR-25, RULE-11, DESIGN.md]`
- **Arsip Permanen:** `docs/specs/issue-57-feat-mobile-owner-reports.md`

---

## 1. Kontrak Antarmuka & Visual (`DESIGN.md` — `402×874 px` Light Mode)
- Layar `AdminOwnerReportsPage` (`/admin/owner/reports`), filter periode preset (`today`, `7d`, `30d`, `month`) & `custom` `showDateRangePicker` max 90 hari WIB, Kartu KPI Omzet Bersih/Kotor/Pesanan/AOV, Kartu Pembatalan & Refund (`Pending` vs `Selesai`), Rincian Pendapatan & Pengiriman, Top 5 Produk Terlaris, dan Tren Penjualan Harian.

---

## 2. Rencana Strict TDD & 4-Tier Gate
- Red -> Green -> Refactor pada `mobile/lib/features/admin_reports/**`, `app_router.dart`, `app.dart`, `main.dart`.
- Gate: `flutter analyze`, `flutter test` penuh, `flutter build apk --debug`, Golden PNG `402×874 px`, & Adversarial Code Review `CLEAN`.
