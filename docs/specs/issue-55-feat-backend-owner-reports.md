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
  ```json
  {
    "period": "30d",
    "start_date": "2026-11-08",
    "end_date": "2026-12-07",
    "timezone": "Asia/Jakarta",
    "currency": "IDR",
    "summary": {
      "total_gross_revenue": 1250000,
      "total_net_revenue": 1050000,
      "refunded_or_cancelled_amount": 150000,
      "pending_refund_amount": 50000,
      "completed_refund_amount": 100000,
      "cancel_requested_amount": 50000,
      "paid_orders_count": 10,
      "net_orders_count": 7,
      "completed_orders_count": 5,
      "in_progress_orders_count": 2,
      "cancel_requested_orders_count": 1,
      "cancelled_or_refunded_orders_count": 2,
      "average_order_value": 150000,
      "total_product_subtotal": 920000,
      "total_shipping_cost": 110000,
      "total_protective_packaging_fee": 40000,
      "total_voucher_discount": 20000,
      "expedition_orders_count": 5,
      "pickup_orders_count": 2
    },
    "top_products": [
      {
        "product_id": 10,
        "product_name": "Monstera Deliciosa Variegata",
        "product_slug": "monstera-deliciosa-variegata",
        "total_quantity": 6,
        "total_revenue": 740000,
        "orders_count": 4
      }
    ],
    "daily_breakdown": [
      {
        "date": "2026-12-07",
        "orders_count": 2,
        "net_revenue": 320000
      }
    ]
  }
  ```

---

## 2. Aturan Domain & Optimasi SQL (Resolusi C1–C4, W1–W7)
1. **Partisi Ketat Status Pembayaran & Refund (C1):**
   Semua pesanan yang masuk hitungan laporan harus memiliki `o.payment_status = 'paid'` dalam periode. Mereka dipartisi mutlak menjadi 3 kelompok saling lepas:
   - **Batal / Refund (`cancelled_or_refunded`):** `o.status = 'cancelled' OR o.refund_status IN ('pending', 'completed')` (menangkap pembatalan disetujui `Owner` maupun webhook `refund`/`partial_refund` Midtrans yang hanya mengubah `refund_status`). Dipecah lebih lanjut: `pending_refund_amount` (`refund_status = 'pending'`) vs `completed_refund_amount` (`refund_status = 'completed'`).
   - **Sedang Ajukan Batal (`cancel_requested`):** `o.status = 'cancel_requested'` dan `refund_status` bukan `'pending'`/`'completed'`.
   - **Pesanan Bersih (`net`):** `o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed')` dan `(o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed'))`. Terdiri dari `completed_orders_count` (`status = 'completed'`) dan `in_progress_orders_count` (`processing`, `shipped`, `ready_for_pickup`).
   - **Invariant Keuangan:** `paid_orders_count == net_orders_count + cancel_requested_orders_count + cancelled_or_refunded_orders_count`, dan `total_gross_revenue == total_net_revenue + cancel_requested_amount + refunded_or_cancelled_amount`.
2. **Boundary Half-Open & `UNION ALL` Index Scan (W1, W4):**
   - Rentang waktu query dikonversi ke batas UTC half-open: `[startUtcSql, endExclusiveUtcSql)` dengan `$endExclusiveUtc = $endWib->modify('+1 day')->setTime(0, 0, 0)->setTimezone(new DateTimeZone('UTC'))`.
   - Memanfaatkan index komposit `idx_orders_payment_paid_at (payment_status, paid_at)` melalui `UNION ALL` dua cabang terpisah agar tidak memicu *full scan* pada `OR ... created_at`:
     - Cabang 1: `WHERE o.payment_status = 'paid' AND o.paid_at >= ? AND o.paid_at < ?`
     - Cabang 2: `WHERE o.payment_status = 'paid' AND o.paid_at IS NULL AND o.created_at >= ? AND o.created_at < ?`
3. **`ONLY_FULL_GROUP_BY` & Cast `(int)` Anti-`TypeError` (C2, C3):**
   - Karena `Database.php` menyetel `'numberNative' => false`, seluruh hasil `SUM(...)` dan `COUNT(...)` wajib di-cast `(int)` sebelum operasi aritmetika. `average_order_value = $netOrdersCount > 0 ? intdiv($totalNetRevenue, $netOrdersCount) : 0`.
   - `top_products` (maks 5) mengagregasi pesanan bersih via `JOIN products p ON p.id = oi.product_id` dan `GROUP BY oi.product_id, p.name, p.slug`, diurutkan `total_quantity DESC, total_revenue DESC, oi.product_id ASC`. *(Nilai `total_revenue` merupakan bruto `SUM(oi.line_subtotal)` sebelum diskon voucher level-order).*
   - `daily_breakdown` mengelompokkan pesanan bersih berdasarkan tanggal lokal WIB menggunakan `DATE(DATE_ADD(effective_paid_at, INTERVAL 7 HOUR))` (portabel tanpa `CONVERT_TZ`) dan mengisi seluruh tanggal `[start_date..end_date]` dengan `0` untuk hari tanpa transaksi bersih.
4. **Migrasi Idempoten (W5) & OpenAPI Scorecard `>= B` (W3):**
   - `2026-12-08-000016_AddOrdersPaymentReportIndex.php` memeriksa `$this->db->tableExists('orders')` & `SHOW INDEX` sebelum `ADD/DROP INDEX idx_orders_payment_paid_at`.
   - `openapi.json` melengkapi `summary`, `description`, `operationId`, `Cache-Control` response header, `description` & `example` di setiap schema/parameter baru, tanpa nama field mengandung `token` atau `key`.

---

## 3. Peta Berkas Terdampak (Blast Radius)
- **Modifikasi:** `backend/app/Config/Routes.php`, `backend/app/Config/Services.php`, `docs/api/openapi.json`
- **Baru:** `backend/app/Database/Migrations/2026-12-08-000016_AddOrdersPaymentReportIndex.php`, `backend/app/Services/Report/OwnerSalesReportService.php`, `backend/app/Controllers/Api/V1/AdminOwnerReportController.php`, `backend/tests/unit/OwnerSalesReportServiceTest.php`, `backend/tests/feature/OwnerSalesReportApiTest.php`
