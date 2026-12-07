# [TECH SPEC] [FEAT] Issue #57: Layar Laporan Ringkas Penjualan Eksklusif Owner (`E3-S4b`)
- **Target GitHub Issue:** #57 (`E3-S4b`, Fase 2/2 dari Epik `E3-S4` — `docs/epics/e3-s4-owner-sales-reports.md`)
- **Branch Terkait:** `feature/issue-57-mobile-owner-reports`
- **Traceability (`PRD.md`):** `[Covers: FR-25, RULE-11, DESIGN.md]`
- **Arsip Permanen:** `docs/specs/issue-57-feat-mobile-owner-reports.md`

---

## 1. Kontrak Antarmuka & Visual (`DESIGN.md` — `402×874 px` Light Mode)
- **Tema & Token:** Terkunci `AppTheme.light` (`AppColors.canvasBg`, `AppColors.surfaceCard`, `AppColors.surfaceBotanicalTint`, `AppColors.surfaceWarmPaper`, `AppColors.borderSubtle`, `AppColors.stateSuccess`, `AppColors.stateWarning`, `AppColors.stateDanger`). Angka mata uang (`formatRupiah`), jumlah pesanan, dan tanggal memakai `AppTypography.price` / `AppTypography.tabularMeta` (`FontFeature.tabularFigures()`). Bebas emoji/badge dekoratif.
- **Layar `AdminOwnerReportsPage` (`required VoidCallback onBack` — rute `/admin/owner/reports`):**
  1. **AppBar:** Tombol Back memanggil `widget.onBack` (`AppRouter`: `context.canPop() ? context.pop() : context.go(AppRoutes.admin)`), judul `'Laporan Penjualan'`, aksi `Refresh` (`IconButton` min `48×48`).
  2. **Bar Filter Periode (`SingleChildScrollView` horizontal):**
     - `ChoiceChip` (`materialTapTargetSize: MaterialTapTargetSize.padded`): `'Hari Ini'` (`today`), `'7 Hari'` (`7d`), `'30 Hari'` (`30d` default), `'Bulan Ini'` (`month`), & `'Pilih Tanggal'` (`custom`). Mengetuk `'Pilih Tanggal'` selalu membuka `showDateRangePicker` (berlabel Indonesia `helpText: 'Pilih Rentang Tanggal'`, `cancelText: 'Batal'`, `confirmText: 'Terapkan'`, `saveText: 'Terapkan'`) agar rentang dapat diubah kapan saja.
     - **WIB & Picker Guard:** `todayWib` dihitung dari `DateTime.now().toUtc().add(const Duration(hours: 7))` dinormalisasi ke `DateTime(y, m, d)`; `lastDate = initialEnd.isAfter(todayWib) ? initialEnd : todayWib` (clamp `initialDateRange` dalam `[firstDate, lastDate]`). Rentang `> 90 hari` inklusif (dihitung berbasis UTC murni: `DateTime.utc(end.y, end.m, end.d).difference(DateTime.utc(start.y, start.m, start.d)).inDays + 1 <= 90`) ditolak dengan `SnackBar` tanpa mengubah state/report sebelumnya. Format parameter API `YYYY-MM-DD` langsung dari `.year/.month/.day` tanpa `.toUtc()`.
  3. **5 State Wajib (Deterministik):**
     - *Ganti Periode (`selectPeriod` / `selectCustomRange`):* Kosongkan `report` (`clearReport: true`), bersihkan error, increment `_reqSeq` (chip tetap dapat diketuk agar tidak terblokir jaringan lambat). Jika gagal, tampilkan Error State penuh + tombol `ElevatedButton('Coba Lagi', minimumSize: Size(120, 48))` — mencegah angka omzet periode lama tampil di bawah label periode baru.
     - *Refresh Periode Sama (`refresh`):* Pertahankan `report` + tampilkan `LinearProgressIndicator` non-blocking; bila gagal tampilkan `SnackBar` (`actionFailure`) dan pertahankan `report`.
     - *Empty (`paidOrdersCount == 0 && netOrdersCount == 0`):* Tampilkan ringkasan nol rapi plus kartu informasi `'Belum ada transaksi terbayar pada periode ini.'`.
     - *Populated (`402×874 px` Responsif):*
       - **Kartu KPI Utama (2×2 Grid dengan `FittedBox(fit: BoxFit.scaleDown)`):** `Omzet Bersih` (`totalNetRevenue`), `Omzet Kotor` (`totalGrossRevenue`), `Pesanan Bersih` (`netOrdersCount`, pecahan `completedOrdersCount` selesai • `inProgressOrdersCount` berjalan), `Rata-rata Order` (`averageOrderValue`).
       - **Kartu Pembatalan & Refund:** `Ajuan Batal` (`cancelRequestedOrdersCount` / `cancelRequestedAmount`), `Batal / Refund` (`cancelledOrRefundedOrdersCount` / `refundedOrCancelledAmount`), `Menunggu Refund` (`pendingRefundAmount`, warna `stateWarning`), `Refund Selesai` (`completedRefundAmount`, warna `stateSuccess`).
       - **Kartu Rincian Pendapatan & Pengiriman:** `Subtotal Produk`, `Ongkos Kirim`, `Kemasan Protektif`, `Diskon Voucher` (`totalVoucherDiscount > 0 ? '-${formatRupiah(totalVoucherDiscount)}' : formatRupiah(0)`), `Ekspedisi` vs `Ambil di Toko`.
       - **Top 5 Produk Terlaris (`Bruto Produk` sebelum voucher):** Baris ranking `1..5`, `Expanded(child: Text(productName, maxLines: 2, overflow: TextOverflow.ellipsis))`, qty terjual, jumlah pesanan, & `formatRupiah(totalRevenue)`.
       - **Tren Penjualan Harian:** Daftar hari bertransaksi bersih (`ordersCount > 0`) terurut terbaru di atas (`dd/MM/yyyy WIB`, `ordersCount` order, `formatRupiah(netRevenue)`), dengan fallback eksplisit `'Belum ada transaksi bersih pada periode ini.'` bila seluruh hari bernilai `0`.

---

## 2. Arsitektur Feature `admin_reports/` & DI Wiring
- **Baru `mobile/lib/features/admin_reports/`:**
  - `domain/owner_sales_report.dart`: penuh **8 root**, **19 summary**, **6 top_products**, **3 daily_breakdown** field sinkron 100% dengan `OwnerSalesReportService.php` & `openapi.json`.
  - `domain/admin_reports_repository.dart`, `data/admin_reports_models.dart`, `data/admin_reports_remote_datasource.dart`, `data/admin_reports_repository_impl.dart`.
  - `presentation/cubit/owner_sales_report_cubit.dart` & `presentation/pages/admin_owner_reports_page.dart`.
- **DI Wiring (`AppAuthDependencies`, `app.dart`, `main.dart`, `app_router.dart`):**
  - Tambahkan `adminReportsRepository` ke `AppAuthDependencies` dan `main.dart` (`adminReportsRepository: deps.adminReportsRepository`).
  - Di `app.dart`, jaga `widget.adminReportsRepository` tetap nullable pada jalur test agar `shell_navigation_test.dart` tetap utuh.
  - Di `app_router.dart`, tambah `if (adminReportsRepository == null) AppRoutes.adminOwnerReports,` di `shellPaths` dan `GoRoute(path: AppRoutes.adminOwnerReports, ...)`.

---

## 3. Rencana Strict TDD & 4-Tier Gate
- **Red -> Green:** `admin_reports_fixtures.dart`, `admin_reports_models_and_repo_test.dart`, `owner_sales_report_cubit_test.dart`, `admin_owner_reports_page_test.dart`, & `admin_owner_reports_golden_test.dart` (`402×874 px` Light Mode + inspeksi fisik PNG).
- **Gate:** `flutter analyze` (`0`), `flutter test` penuh, `flutter build apk --debug --android-skip-build-dependency-validation`, Golden PNG, & Adversarial Code Review `CLEAN`.

## 🖼️ Prototype Manifest (Penpot — Batch 6: Laporan Penjualan Owner)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS`
- **Daftar Board & Wiring (`0 missing`):**
  - `A6-06 — Laporan Penjualan & Ekspor (Owner)` (`24e0a147-b533-80e0-8009-0f7574a140db`): eksklusif `10` (Owner); 5 filter periode (`Hari Ini`, `7 Hari`, `30 Hari`, `Bulan Ini`, `Tanggal`), 4 kartu KPI omzet & pesanan bersih, ringkasan pembatalan/refund WIB, Top Produk Terlaris, & Tren Penjualan Harian.

