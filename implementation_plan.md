# [TECH SPEC] [FEAT] Issue #55: REST API Laporan Ringkas Penjualan Eksklusif Owner (`E3-S4a`)
- **Target GitHub Issue:** #55 (`E3-S4a`, Fase 1/2 dari Epik `E3-S4` — `docs/epics/e3-s4-owner-sales-reports.md`)
- **Branch Terkait:** `feature/issue-55-backend-owner-reports`
- **Traceability (`PRD.md`):** `[Covers: FR-25, RULE-11, RULE-1, RULE-7, RULE-8]`
- **Arsip Permanen:** `docs/specs/issue-55-feat-backend-owner-reports.md`

---

## 1. Kontrak API & Skema JSON (`Contract-First` — `GET /api/v1/admin/owner/reports/sales`)
- **Otorisasi & Cache:** `['auth', 'role:owner', 'ratelimit:60,60,owner_reports_read']` + controller defense-in-depth (`requireAuthenticatedUser()` + role check `'owner'`). `Guest` ➔ `401`, `Customer`/`Staff` ➔ `403`, `Owner` ➔ `200 OK` dengan header `Cache-Control: no-store, no-cache, must-revalidate, max-age=0` & `Pragma: no-cache`.
- **Query Parameter:**
  - `period`: `today` | `7d` | `30d` (default bila kosong/tidak dikirim) | `month` | `custom`
  - `start_date`: wajib `YYYY-MM-DD` (hanya valid saat `period=custom`)
  - `end_date`: wajib `YYYY-MM-DD` (hanya valid saat `period=custom`)
- **Rumus Rentang Periode Inklusif (`Asia/Jakarta` WIB):**
  - `today`: `[today .. today]` (1 hari)
  - `7d`: `[today - 6 days .. today]` (7 hari inklusif)
  - `30d`: `[today - 29 days .. today]` (30 hari inklusif)
  - `month`: `[tanggal 1 bulan ini .. today]` (Month-to-Date)
  - `custom`: `[start_date .. end_date]`, syarat `start_date <= end_date` dan `$start->diff($end)->days <= 89` (maksimal **90 hari inklusif**).
- **Struktur `data` JSON (`OwnerSalesReportData`):**
  - `period`, `start_date`, `end_date`, `timezone` (`"Asia/Jakarta"`), `currency` (`"IDR"`)
  - `summary`: `total_gross_revenue`, `total_net_revenue`, `refunded_or_cancelled_amount`, `pending_refund_amount`, `completed_refund_amount`, `cancel_requested_amount`, `paid_orders_count`, `net_orders_count`, `completed_orders_count`, `in_progress_orders_count`, `cancel_requested_orders_count`, `cancelled_or_refunded_orders_count`, `average_order_value`, `total_product_subtotal`, `total_shipping_cost`, `total_protective_packaging_fee`, `total_voucher_discount`, `expedition_orders_count`, `pickup_orders_count`
  - `top_products`: daftar maks 5 `{product_id, product_name, product_slug, total_quantity, total_revenue, orders_count}`
  - `daily_breakdown`: daftar kronologis harian `{date, orders_count, net_revenue}`

---

## 2. Rencana Strict TDD & Verifikasi
- **Red Phase:** `OwnerSalesReportServiceTest.php` & `OwnerSalesReportApiTest.php`
- **Green Phase:** Migrasi `000016`, `OwnerSalesReportService`, `AdminOwnerReportController`, `Routes.php`, `Services.php`, `openapi.json`
- **Gate:** `php -l`, `phpunit` penuh, `api_linter.py`, `api_scorecard.py --min-grade B`, `breaking_change_detector.py`, `MCP MySQL`, & Adversarial Code Review `CLEAN`.
