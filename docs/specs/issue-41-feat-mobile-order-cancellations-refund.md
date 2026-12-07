# Tech Spec — Issue #41: Mobile Flutter Pembatalan Bertingkat Customer, Status Refund, & Pusat Persetujuan Batal/Refund Eksklusif `Owner` (`E2-S8b`)

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#41`
- **Branch Resmi:** `feature/issue-41-mobile-order-cancellations-refund`
- **Prasyarat Terpenuhi:** `E2-S8a` (#38 / PR #39) & `E2-S7b` (#36 / PR #37)
- **Domain Modul:** Mobile Flutter (`cart_checkout` entities/models, `orders` data/domain/presentation, & `AppRouter`)

## 2. Kontrak Data & Repository (`E2-S8a` Sync)
1. **`OrderSummary` & `OrderModel` (`cart_checkout_entities.dart`, `cart_checkout_models.dart`):**
   - Tambah properti opsional nullable:
     - `int? cancellationReviewedBy` (`json['cancellation_reviewed_by']`)
     - `String? cancellationReviewedAt` (`json['cancellation_reviewed_at']`)
2. **`OwnerCancellationTab` (`order_tracking_entities.dart`):**
   - `pending` (`'pending'`, `'Menunggu Keputusan'`)
   - `approvedRefundPending` (`'approved_refund_pending'`, `'Menunggu Refund'`)
   - `refundCompleted` (`'refund_completed'`, `'Refund Selesai'`)
   - `all` (`'all'`, `'Semua'`)
3. **`OrdersRemoteDatasource`, `OrdersRepository`, `OrdersRepositoryImpl`:**
   - `Future<ApiResult<OrderSummary>> cancelCustomerOrder({required int orderId, String? reason})` -> `POST /orders/$orderId/cancel` dengan JSON `{}` (jika `reason` null/kosong) atau `{'reason': reason.trim()}`.
   - `Future<ApiResult<PaginatedOrdersResult>> fetchOwnerCancellations({OwnerCancellationTab tab = OwnerCancellationTab.pending, int page = 1, int perPage = 20, String query = ''})` -> `GET /admin/owner/cancellations`.
   - `Future<ApiResult<OrderSummary>> approveCancellation(int orderId)` -> `POST /admin/owner/cancellations/$orderId/approve` (`data: <String, dynamic>{}`).
   - `Future<ApiResult<OrderSummary>> rejectCancellation(int orderId)` -> `POST /admin/owner/cancellations/$orderId/reject` (`data: <String, dynamic>{}`).
   - `Future<ApiResult<OrderSummary>> markRefundCompleted(int orderId)` -> `PATCH /admin/owner/cancellations/$orderId/refund` (`data: {'refund_status': 'completed'}`).

## 3. Kontrak Antarmuka & Perilaku UI (`DESIGN.md`, `402 × 874 px`, Light Mode)
1. **Customer — Pembatalan Bertingkat (`CustomerOrdersPage`, `CustomerOrderDetailPage`, `CustomerOrderCard`):**
   - **Visibilitas Tombol *Batalkan Pesanan*:**
     - Muncul pada `status == 'pending_payment'` (batal instan) dan `status == 'processing' && paymentStatus == 'paid'` (ajukan batal ber-alasan).
     - Tidak muncul pada `cancel_requested`, `shipped`, `ready_for_pickup`, `completed`, maupun `cancelled` (`RULE-7`).
   - **Dialog Konfirmasi Batal Instan (`pending_payment`) & Semua `AlertDialog.actions`:**
     - Menampilkan ringkasan kode pesanan dan pesan bahwa stok akan dikembalikan ke toko, serta tombol `Kembali` (`TextButton`) dan `Ya, Batalkan` (`ElevatedButton` dengan override `minimumSize: const Size(88, 44)` agar tidak melebar `double.infinity`). Override `minimumSize: const Size(88, 44)` wajib di seluruh `AlertDialog.actions` baru.
   - **Dialog Pengajuan Batal (`processing`):**
     - Wajib mengisi input teks alasan pembatalan: dinormalisasi dengan `replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()` dan divalidasi panjang Unicode `.runes.length` `5..255` (sinkron `mb_strlen(..., 'UTF-8')` backend `E2-S8a`), tombol `Kembali` dan `Kirim Pengajuan`.
   - **Layout Kartu & Bottom CTA (`402 px` Anti-Overflow):**
     - `CustomerOrderCard` pada `pending_payment`: baris tombol aksi di bawah baris `Total Belanja` dalam `Row` (`Expanded(OutlinedButton('Batalkan'))` + `SizedBox(width: AppSpacing.sm)` + `Expanded(ElevatedButton('Bayar Sekarang'))`). Untuk `processing && paid`: `OutlinedButton('Ajukan Batal')` di kanan `Total Belanja`.
     - `CustomerOrderDetailPage._buildBottomCta`: ganti `SizedBox(height: 48)` dengan `ConstrainedBox(constraints: const BoxConstraints(minHeight: 48))`, tampilkan `Row` (`Batalkan` + `Bayar Sekarang`) pada `pending_payment`, dan `OutlinedButton('Ajukan Pembatalan')` pada `processing && paid`.
   - **Penanganan `409 ORDER_PAYMENT_EXPIRED`:**
     - Saat `cancelOrder` menerima `ServerFailure(code: 'ORDER_PAYMENT_EXPIRED')`, cubit otomatis memuat ulang detail/daftar pesanan dari server agar status tersinkronisasi (`cancelled`/`expired`) dan menampilkan pesan informatif ke pengguna.
   - **Tampilan Status & Refund (`OrderDetailStatusSection` & `CustomerOrderCard`):**
     - Menampilkan banner `cancel_requested` beserta `cancellationReason`, status `refund_status` (`Menunggu Refund` / `Refund Selesai` sesuai `RULE-8`), serta riwayat `cancellationReason` & waktu tinjau `Owner` pada status `cancelled` (bila ada) dan catatan penolakan informatif bila `status == 'processing' && cancellationReviewedAt != null`.
2. **Owner — Pusat Persetujuan Batal & Refund (`OwnerCancellationsPage`, `OwnerCancellationsCubit`, `AppRouter`):**
   - **Akses Eksklusif `Owner` (`RULE-11`):**
     - `AppRouter`: ubah `shellPaths` menjadi `if (ordersRepository == null) AppRoutes.adminOwnerCancellations`, arahkan ke `OwnerCancellationsPage` dalam `BlocProvider<OwnerCancellationsCubit>`, dan hubungkan `onMutationSuccess: () => adminOrdersRefreshSignal?.value++`. `_guardRedirect` tetap mengarahkan `Staff` kembali ke `/admin`.
   - **Struktur Layar (`402 × 874 px`):**
     - `AppBar`: tombol kembali + judul `Persetujuan Batal & Refund` + divider `AppColors.borderSubtle`.
     - `OrdersFilterHeader<OwnerCancellationTab>` (4 tab + search bar `Cari kode pesanan, pelanggan, atau resi...`).
     - 5 State: `Loading`, `Error` + `Coba Lagi`, `Empty` + `Reset Filter`/`Muat Ulang`, `Populated` (`RefreshIndicator` + pagination load-more), dan per-card `isBusy` lock saat submit.
   - **Aksi di Kartu (`OwnerCancellationCard`):**
     - Menampilkan kode order, tanggal pengajuan/pembuatan, badge status order & refund (`Menunggu Refund` / `Refund Selesai`), ringkasan pelanggan (`name` & `phone`/`email`), item ringkas + total rupiah (`FontFeature.tabularFigures()`), serta alasan pembatalan customer.
     - Saat `status == 'cancel_requested'`: susun tombol secara vertikal (`Column`: `ElevatedButton` full-width `Setujui & Pulihkan Stok`, jarak `AppSpacing.sm`, lalu `OutlinedButton` full-width `Tolak Ajuan`) agar bebas overflow di `336 px` dan bebas crash `w=Infinity`, masing-masing dengan dialog konfirmasi eksplisit.
     - Saat `status == 'cancelled' && refundStatus == 'pending'`: tampilkan tombol full-width **Tandai Refund Selesai** (`ElevatedButton`) dengan dialog konfirmasi eksplisit.
     - Setelah mutasi sukses, perbarui item / hapus item dari tab yang tidak lagi cocok (mis. dari tab `pending` pindah ke `approved_refund_pending` / `refund_completed`), dan picu `adminOrdersRefreshSignal` agar daftar Pesanan Masuk ikut segar.

## 4. Blast Radius Berkas
- **Dimodifikasi:**
  - `mobile/lib/features/cart_checkout/domain/cart_checkout_entities.dart`
  - `mobile/lib/features/cart_checkout/data/cart_checkout_models.dart`
  - `mobile/lib/features/orders/domain/order_tracking_entities.dart`
  - `mobile/lib/features/orders/domain/orders_repository.dart`
  - `mobile/lib/features/orders/data/orders_remote_datasource.dart`
  - `mobile/lib/features/orders/data/orders_repository_impl.dart`
  - `mobile/lib/features/orders/presentation/cubit/customer_orders_cubit.dart`
  - `mobile/lib/features/orders/presentation/cubit/customer_order_detail_cubit.dart`
  - `mobile/lib/features/orders/presentation/widgets/order_list_utils.dart`
  - `mobile/lib/features/orders/presentation/widgets/customer_order_card.dart`
  - `mobile/lib/features/orders/presentation/widgets/order_detail_sections.dart`
  - `mobile/lib/features/orders/presentation/pages/customer_orders_page.dart`
  - `mobile/lib/features/orders/presentation/pages/customer_order_detail_page.dart`
  - `mobile/lib/core/router/app_router.dart`
  - `mobile/test/fixtures/orders_fixtures.dart`
  - `mobile/test/features/orders/orders_model_repository_test.dart`
  - `mobile/test/features/orders/orders_cubits_test.dart`
  - `mobile/test/features/orders/orders_pages_widget_test.dart`
- **Baru:**
  - `mobile/lib/features/orders/presentation/cubit/owner_cancellations_state.dart`
  - `mobile/lib/features/orders/presentation/cubit/owner_cancellations_cubit.dart`
  - `mobile/lib/features/orders/presentation/widgets/owner_cancellation_card.dart`
  - `mobile/lib/features/orders/presentation/pages/owner_cancellations_page.dart`
  - `mobile/test/golden/owner_cancellations_golden_test.dart` + Golden PNG (`402 × 874 px`)

## 🖼️ Prototype Manifest (Penpot — Batch 4: Customer Cancellation & Refund)
- **Page Penpot:** `v2 — Customer App` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(porsi Owner `A6-02` ditambahkan di Batch 6 pada `v2 — Mode Admin`)*
- **Daftar Board & Wiring (`0 missing`):**
  - `B4-01 — Detail Pesanan Diproses (Ajukan Pembatalan)` (`24e0a147-b533-80e0-8009-0f71574aed9a`): pengajuan pembatalan pesanan lunas ber-alasan (perlu persetujuan Owner) -> `B4-03`.
  - `B4-03 — Detail Pesanan Dibatalkan (Status Refund)` (`24e0a147-b533-80e0-8009-0f71d4b5eff8`): status `Dibatalkan`, kartu pelacakan `Menunggu Refund` (`Rp195.000`), tombol `Hubungi Bantuan` -> `B1-04`, `Beli Lagi` -> `B3-01a`.

## 🖼️ Prototype Manifest (Penpot — Batch 6: Persetujuan Batal & Refund Owner)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS`
- **Daftar Board & Wiring (`0 missing`):**
  - `A6-02 — Persetujuan Batal & Refund (Owner)` (`24e0a147-b533-80e0-8009-0f74d835c90f`): eksklusif `10` (Owner) & tautan lintas dari `A5-05` (`Ajuan Batal`); 4 tab (`Menunggu`, `Refund`, `Selesai`, `Semua`), aksi `Setujui & Pulihkan Stok` / `Tolak Ajuan Pembatalan` & `Tandai Refund Selesai`.


