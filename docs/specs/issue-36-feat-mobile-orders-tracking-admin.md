# Tech Spec & Kontrak Antarmuka — Issue #36: Mobile Flutter *Pesanan Saya* & Kelola Pesanan Admin + Resi (`E2-S7b`)

> *Diperbarui setelah Adversarial Plan Review 3-Lensa (`995be1a9` — menutup seluruh 1 CRITICAL, 6 WARNING, 2 NOTE, serta keputusan navigasi PaymentStatusPage).*

## 1. Identitas Tiket & Panduan Branch
- **Issue Target:** `#36`
- **Branch Resmi:** `feature/issue-36-mobile-orders-tracking-admin`
- **Prasyarat:** `E2-S7a` (Issue #34 / PR #35) ter-merge di `main` (`29e5d02`).
- **Acuan Kontrak Visual (`402 × 874 px`, Light Mode Terkunci, Zero AI-Slop):**
  - Seluruh warna memakai token `AppColors`; **0 hardcoded `Color(0xFF...)`**.
  - Seluruh angka harga (`Rp`), berat, qty item, dan total mengaktifkan `FontFeature.tabularFigures()`.
  - Touch target seluruh tombol, chip, dan item kartu minimum `44 × 44 px`.
  - Status `cancel_requested` (*Ajuan Batal*) dan `refundStatus` (*Menunggu Refund* / *Refund Selesai*) dirender secara informatif *read-only* tanpa tombol mati/"Segera Hadir" untuk fitur `E2-S8` maupun `E3-S2` (*Zero AI-Slop*).

## 2. Model Domain, DTO, & Sinkronisasi `CartCubit`
1. **Perluasan Kompatibel `OrderSummary` & `OrderModel` (`cart_checkout_entities.dart`, `cart_checkout_models.dart`):**
   - Entity `OrderCustomerSummary` (`id`, `name`, `email`, `phone`) & `OrderCustomerModel.fromJson`.
   - Field opsional nullable pada `OrderSummary`: `shippedAt`, `completedAt`, `cancellationRequestedAt`, dan `customer` (`OrderCustomerSummary?`).
2. **Entitas Fitur `orders` (`mobile/lib/features/orders/domain/order_tracking_entities.dart`):**
   - `CustomerOrderTab`: `all`, `unpaid`, `processing`, `inDelivery` (`in_delivery`), `completed`, `cancelled`.
   - `AdminOrderTab`: `all`, `unpaid`, `processing`, `cancelRequested` (`cancel_requested`), `inDelivery` (`in_delivery`), `completed`, `cancelled`.
   - `PaginatedOrdersResult`: `items`, `page`, `perPage`, `total`, `totalPages` (default `0` saat kosong; `hasMore => page < totalPages`).
   - `BuyAgainAddedItem`, `BuyAgainSkippedItem`, `BuyAgainResult` (`addedItems`, `skippedItems`, `cart`).
3. **Sinkronisasi `CartCubit` (`replaceCartSummary`):**
   - Satu nama method kanonik: `CartCubit.replaceCartSummary(CartSummary summary, {Iterable<int> selectProductIds = const []})`.
   - Menginkremen `++_mutationSeq` agar `loadCart()` in-flight tidak menimpa hasil *Beli Lagi*, memindahkan status ke `CartStatus.loaded`, dan menjaga `selectedIds` lama yang masih valid ditambah item baru yang ID produknya ada di `selectProductIds`.
   - UI `CustomerOrdersPage` / `CustomerOrderDetailPage` memakai callback opsional `ValueChanged<BuyAgainResult>? onBuyAgainSuccess` (aman bila `cartCubit == null` di widget test terisolasi).
4. **Kontrak `OrdersRemoteDataSource`:**
   - `fetchCustomerOrders` (`GET /orders`), `fetchCustomerOrderDetail` (`GET /orders/$orderId`), `confirmReceived` (`POST /orders/$orderId/confirm-received`), `buyAgain` (`POST /orders/$orderId/buy-again`).
   - `fetchAdminOrders` (`GET /admin/orders`), `fetchAdminOrderDetail` (`GET /admin/orders/$orderId`), `updateAdminOrderStatus` (`PATCH /admin/orders/$orderId/status` — **hanya menyertakan key `tracking_number` apabila `status == 'shipped'`**).
   - Kata kunci pencarian `q` di-`trim()` dan dipotong/dibatasi maksimal `100` karakter sebelum request API.

## 3. Arsitektur State Management & Lifecycle
- **`CustomerOrdersCubit` & `AdminOrdersCubit`:**
  - `++_requestSeq` race-guard pada `loadOrders()`, `selectTab()`, `search()`, `refresh()`, **dan `loadMore()`**.
  - `selectTab()`, `search()`, `refresh()` selalu me-reset `isLoadingMore: false`.
  - `loadMore()` melakukan deduplikasi berbasis `order.id` saat menggabungkan halaman baru.
  - Saat `buyAgain` gagal `409 BUY_AGAIN_UNAVAILABLE`, menampilkan pesan otoritatif `failure.message` melalui `actionError`.
- **`CustomerOrderDetailCubit` & `AdminOrderDetailCubit`:**
  - `isActionSubmitting` guard agar bebas double-submit.
  - Di `AdminOrderDetailCubit.updateStatus()`: bila server membalas `statusCode == 409` (`ORDER_CANCELLATION_PENDING` / `INVALID_ORDER_STATUS_TRANSITION`), cubit otomatis memanggil ulang `getAdminOrderDetail(orderId)` sembari mempertahankan `actionError` agar tombol UI langsung selaras dengan status terbaru.
- **Dialog Resi (`ShipOrderDialog` — `StatefulWidget`):**
  - `ShipOrderDialog` wajib menjadi `StatefulWidget` mandiri yang memiliki dan men-`dispose()` `TextEditingController`-nya sendiri di `State.dispose()` (tidak pernah di-`dispose()` oleh pemanggil pasca-`showDialog`).
  - Wajib melakukan `.trim()` sebelum validasi panjang `3..100` char dan pola `^[A-Za-z0-9\-/_ ]+$`, lalu mengirim string yang sudah di-`trim()`.

## 4. Kontrak Rute, RBAC, & Refresh Lintas Halaman
- `AppRoutes.customerOrderDetail = '/orders/:id'`, `AppRoutes.adminOrderDetail = '/admin/orders/:id'`.
- `redirect_sanitizer.dart`: perketat regex ke `RegExp(r'^/orders/[1-9]\d{0,17}$')` agar aman terhadap batas integer 64-bit.
- `AppRouter.create(...)` & `TunasMekarJayaApp`: terima `OrdersRepository? ordersRepository` opsional:
  - Jika `ordersRepository == null`: tab `/orders` merender `ShellPlaceholderView`; `/orders/:id` merender `_SecondaryCustomerPage`; `/admin/orders` masuk `shellPaths`; `/admin/orders/:id` redirect/fallback ke `/admin` (menjaga `shell_navigation_test` tetap lulus).
  - Jika `ordersRepository != null`: tab `/orders` di-key berdasarkan `session.user.id` (`ValueKey('customer_orders_${userId}')`), me-listen `ValueListenable<int>` sinyal refresh (terpicu saat kembali dari `/orders/:id/payment`, `/checkout`, atau `onViewOrders` di `PaymentStatusPage`/`OrderCreatedPage`), dan di `AppRoutes.orderPayment`, `onBackHome` memakai `context.canPop() ? context.pop(true) : context.go(AppRoutes.home)` (mengembalikan control ke caller bila di-`push` dari `/orders` tanpa mengubah perilaku fallback `/home` untuk deep-link/checkout).

## 5. Peta Modul Terstruktur (`< 250` Baris/File)
- `mobile/lib/features/orders/domain/`: `order_tracking_entities.dart`, `orders_repository.dart`
- `mobile/lib/features/orders/data/`: `orders_models.dart`, `orders_remote_datasource.dart`, `orders_repository_impl.dart`
- `mobile/lib/features/orders/presentation/cubit/`:
  - `customer_orders_state.dart`, `customer_orders_cubit.dart`
  - `customer_order_detail_state.dart`, `customer_order_detail_cubit.dart`
  - `admin_orders_state.dart`, `admin_orders_cubit.dart`
  - `admin_order_detail_state.dart`, `admin_order_detail_cubit.dart`
- `mobile/lib/features/orders/presentation/widgets/`:
  - `order_status_badge.dart`
  - `orders_filter_header.dart`
  - `customer_order_card.dart`
  - `admin_order_card.dart`
  - `order_detail_sections.dart`
  - `ship_order_dialog.dart`
  - `orders_state_views.dart`
- `mobile/lib/features/orders/presentation/pages/`:
  - `customer_orders_page.dart`
  - `customer_order_detail_page.dart`
  - `admin_orders_page.dart`
  - `admin_order_detail_page.dart`

## 🖼️ Prototype Manifest (Penpot — Batch 4: Customer Orders Tracking)
- **Page Penpot:** `v2 — Customer App` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(porsi Admin `A5-05` & `A5-06` ditambahkan di Batch 5 pada `v2 — Mode Admin`)*
- **Daftar Board & Wiring (`0 missing`):**
  - `08c — Etalase: Pesanan (Customer)` (`124ff3e0-d72b-80f8-8009-0d2314fb8636`): upgrade penuh dari placeholder ke Search Bar + 5 Tab Status + 3 kartu pesanan nyata (`Diproses`, `Selesai`, `Menunggu Refund`) + Bottom Nav aktif `Pesanan`.
  - `B4-01 — Detail Pesanan Diproses (Ajukan Pembatalan)` (`24e0a147-b533-80e0-8009-0f71574aed9a`): rincian pembayaran + form ajuan pembatalan ber-alasan -> `B4-03`.
  - `B4-02 — Detail Pesanan Selesai (Ulasan & Beli Lagi)` (`24e0a147-b533-80e0-8009-0f719c5fa1ee`): status selesai, tombol `Tulis Ulasan Produk Ini` -> `B4-04`, `Beli Lagi ke Keranjang` -> `B3-01a`.

## 🖼️ Prototype Manifest (Penpot — Batch 5: Pesanan Masuk Admin & Resi)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS`
- **Daftar Board & Wiring (`0 missing`):**
  - `A5-05 — Pesanan Masuk Admin (7 Tab)` (`24e0a147-b533-80e0-8009-0f73ec520d12`): masuk dari `09` (Staff), `10` (Owner), & `A5-01`; search bar, tab status (`Diproses`, `Ajuan Batal`, `Dikirim`), kartu pesanan -> `A5-06`.
  - `A5-06 — Detail Pesanan Admin & Input Resi` (`24e0a147-b533-80e0-8009-0f73f0a13ce3`): info pelanggan, catatan penanganan, rincian item & kemasan protektif, input resi `JNE88291044512`, CTA `Kirim Pesanan & Simpan Resi` -> `A5-05`.


