---
epic_name: "E3-S4: Laporan Ringkas Penjualan (Owner)"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 3: Pengayaan Etalase, Eksplorasi Fitur & Rilis"
---

# EPIK E3-S4: Laporan Ringkas Penjualan (`Owner`)

## 1. Latar Belakang & Nilai Bisnis
Untuk memantau kesehatan keuangan dan performa penjualan toko secara mandiri tanpa rekapitulasi manual, `Owner` membutuhkan layar **Laporan Ringkas Penjualan** (`FR-25`, `UJ-5`) yang terisolasi ketat dari `Staff` dan `Customer` (`RULE-11`). Laporan menyajikan ringkasan omzet kotor, omzet bersih (pasca pembatalan/refund), jumlah transaksi sukses vs berjalan vs batal/refund, breakdown metode pemenuhan (`Ekspedisi` vs `Ambil di Toko`), rincian biaya pengiriman/kemasan protektif/diskon voucher, daftar produk terlaris, serta tren harian berdasarkan filter periode yang dipilih.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Isolasi Otoritas Eksklusif `Owner` (`RULE-11`):** Endpoint `GET /api/v1/admin/owner/reports/sales` dilindungi `['auth', 'role:owner']` serta rate limit; `Guest` menerima `401`, `Customer`/`Staff` menerima `403`. Di Flutter, rute `/admin/owner/reports` dilindungi `_guardRedirect` (`adminOwnerPrefix`).
2. **Batas Hari WIB (`Asia/Jakarta`) vs Penyimpanan UTC:** Kolom waktu transaksi (`orders.paid_at`, `orders.created_at`) disimpan di MySQL dalam UTC, sedangkan periode kalender pengguna (`today`, `7d`, `30d`, `month`, `custom`) dihitung berbasis tanggal lokal WIB (`Asia/Jakarta`) lalu dikonversi ke rentang UTC di PHP sebelum dikirim ke query SQL (portabel tanpa `CONVERT_TZ` MySQL).
3. **Integritas Omzet (`RULE-1`, `RULE-7`, `RULE-8`):** Pesanan dianggap masuk kategori berbayar hanya bila `payment_status = 'paid'`. Pesanan `paid` yang berstatus `cancelled` dipisahkan sebagai `cancelled_paid_orders_count` & `refunded_amount`, sehingga `total_net_revenue` hanya menjumlahkan pesanan terbayar non-batal (`processing`, `shipped`, `ready_for_pickup`, `completed`).
4. **Anti-DoS & Anti-N+1 Query:** Rentang `custom` maksimal **90 hari**, format tanggal divalidasi ketat `YYYY-MM-DD` (`DateTimeImmutable::getLastErrors`), parameter array ditolak `422`, tabel `orders` diperkuat indeks `(payment_status, paid_at)`, dan agregasi `top_products` (maks 5) dijalankan dalam query tunggal.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E3-S4a`):** Backend REST API Laporan Ringkas Penjualan `Owner`, Migrasi Indeks `orders`, & Kontrak OpenAPI (`backend/`) — **Status: Selesai (Issue #55)**
- [x] **Fase 2 (`E3-S4b`):** Mobile Flutter Layar Laporan Ringkas Penjualan `Owner` (`/admin/owner/reports`), Filter Periode + DateRangePicker, Kartu KPI, Top Produk, & Tren Harian (`mobile/`) — **Status: Selesai (Issue #57)**

## 4. Log Perjalanan, Utang Teknis, & Keputusan Penting
- **[2026-12-07] Inisiasi Epik (`E3-S4`):** Memecah `E3-S4` menjadi Fase 1 Backend (`E3-S4a`, Issue #55) dan Fase 2 Mobile Flutter (`E3-S4b`). Audit `AdminShellPage` menunjukkan menu `Laporan Penjualan` sudah menunjuk ke `AppRoutes.adminOwnerReports`, sedangkan backend belum memiliki endpoint `/admin/owner/reports/sales`.
- **[2026-12-07] Selesai Fase 1 (`E3-S4a` / Issue #55):** Migrasi idempoten `2026-12-08-000016_AddOrdersPaymentReportIndex.php` (`idx_orders_payment_paid_at`), `OwnerSalesReportService` (validasi ketat `period=today|7d|30d|month|custom` WIB➔UTC, rentang half-open + `UNION ALL` anti-OR, partisi saling lepas `net`/`cancel_requested`/`cancelled_or_refunded` termasuk webhook refund & pemisahan `pending_refund_amount`/`completed_refund_amount`, `(int)` cast sebelum `intdiv`, `GROUP BY oi.product_id, p.name, p.slug`, & `daily_breakdown` kronologis UTC+7 maks 90 hari), `AdminOwnerReportController` (`Cache-Control: no-store, no-cache, must-revalidate, max-age=0` + defense-in-depth RBAC), serta `docs/api/openapi.json` (`0 Errors`, `0 Breaking Changes`, tag `"Owner Reports"`). Lulus `158/158` PHPUnit & re-audit `CLEAN`. Siap masuk Fase 2 (`E3-S4b`).
- **[2026-12-07] Selesai Fase 2 (`E3-S4b` / Issue #57):** Implementasi feature `mobile/lib/features/admin_reports/` (`OwnerSalesReport` penuh 8+19+6+3 field, `AdminReportsRemoteDatasource` tanpa `.toUtc()` date shift, `OwnerSalesReportCubit` 1-emit atomik anti-mismatch + `_reqSeq` guard + DST-safe UTC 90-day validation, `AdminOwnerReportsPage` + `admin_owner_report_sections.dart` dengan WIB `showDateRangePicker` lokal, `FittedBox` KPI grid, & `ValueKey` scroll reset), DI wiring (`main.dart`/`app.dart`/`app_router.dart`), serta Golden PNG `402×874 px` Light Mode. Lulus `flutter analyze` (`0`), `330/330` `flutter test`, `flutter build apk --debug`, & Adversarial Code Review `CLEAN`. Epik `E3-S4` selesai penuh (`COMPLETED`).
