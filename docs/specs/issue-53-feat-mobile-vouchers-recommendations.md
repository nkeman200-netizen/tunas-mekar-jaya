# Tech Spec: Mobile Flutter Kelola Voucher Owner & Penerapan Voucher Non-Stackable Checkout (E3-S3b)

- **GitHub Issue:** #53 (`E3-S3b`, Fase 2/2 dari Epik `E3-S3` — `docs/epics/e3-s3-vouchers-recommendations.md`)
- **Branch:** `feature/issue-53-mobile-vouchers-recommendations`
- **Acuan:** `PRD.md` (`FR-28`, `FR-10`, `FR-13`, `RULE-11`, `RULE-14`, `DEC-20`), `ARCHITECTURE.md`, `DESIGN.md`, `docs/api/openapi.json`

---

## 1. Kontrak Antarmuka & Visual (Pengganti `/prototype` Penpot)
- **Tema:** Terkunci Light Mode (`AppTheme.light` — `AppColors.canvasBg`, `AppColors.surfaceCard`, `AppColors.surfaceWarmPaper`, `AppColors.surfaceBotanicalTint`, `AppColors.borderSubtle`, `AppColors.stateSuccess`, `AppColors.stateWarning`, `AppColors.stateDanger`). Dilarang hardcode hex/material color atau emoji/badge dekoratif; angka nominal, kuota, dan tanggal menggunakan `AppTypography.price` / `AppTypography.tabularMeta` (`FontFeature.tabularFigures()`).
- **Viewport:** `402 × 874 px` bebas overflow & clipping; tap target minimal `44 × 48 px` pada semua tombol aksi, filter chip, toggle status, tombol Terapkan/Hapus voucher, dan dialog form. Karena `AppTheme.light` menyetel `ElevatedButton`/`OutlinedButton` `minimumSize: Size.fromHeight(48)` (lebar tak terhingga), tombol `Terapkan` di dalam `Row` pada `CheckoutPage` **WAJIB** menimpa `minimumSize: const Size(88, 48)` dan tombol aksi dialog di `VoucherFormDialog` (`Batal`, `Simpan`) **WAJIB** menimpa `minimumSize: const Size(88, 44)` untuk mencegah *unbounded width crash*.
- **Layar & Komponen:**
  1. **`AdminOwnerVouchersPage` (`/admin/owner/vouchers` — Eksklusif `Owner`):**
     - Search bar `q` (maks `100` char), filter chip (`Semua`, `Aktif`, `Nonaktif`, `Kedaluwarsa`), tombol `+ Tambah Voucher`. Navigasi kembali menggunakan `onBack: () => context.canPop() ? context.pop() : context.go(AppRoutes.admin)` karena `AdminShellPage` memakai `context.go`.
     - `OwnerVoucherCard`: kode uppercase, status chip (`Aktif` / `Nonaktif` / `Kedaluwarsa`), ringkasan potongan (`10% • Maks Rp 25.000` atau `Rp 20.000`), minimal belanja, kuota (`usedCount / quota`), periode berlaku (konversi ke waktu lokal `.toLocal()` saat tampil, kirim `.toUtc().toIso8601String()` saat submit), tombol `Ubah` dan switch/tombol `Aktifkan` / `Nonaktifkan` (guard `togglingIds`, mengirim body eksplisit `{'is_active': !voucher.isActive}`).
     - `VoucherFormDialog`: mendukung Create & Edit (`AlertDialog(scrollable: true)` dengan `AppSpacing.radiusModal` = `16 px` dan tombol aksi berpasangan `minimumSize(88, 44)`). Pada mode Edit bila `usedCount > 0`, field `code` dikunci read-only (`VOUCHER_CODE_IMMUTABLE` guard di klien) dan `quota` memvalidasi `>= max(1, usedCount)`.
     - **Validasi Form & Penanganan Server Error (Selaras `VoucherService.php`):**
       - Regex `code`: `^[A-Z0-9_-]{3,40}$` (uppercase trim, tolak spasi tengah).
       - Nominal `fixed`: minimal `Rp 1.000` (`1000..1000000000`) dan **WAJIB** mengirim `max_discount_amount: null` walaupun sebelumnya user sempat mengetik pada mode `percentage`.
       - `percentage`: `1..100`, `max_discount_amount` opsional minimal `Rp 1.000`.
       - `DatePicker` `firstDate`: gunakan `initialDate.isBefore(DateTime(2024)) ? initialDate : DateTime(2024)` agar voucher historis bisa diedit tanpa `AssertionError`; wajib validasi `expiresAt.isAfter(startsAt)`.
       - Dialog menunggu `Future<AppFailure?> Function(VoucherUpsertInput)` dari `OwnerVouchersCubit` sebelum `Navigator.pop(true)`: jika backend mengembalikan `409` (`VOUCHER_CODE_IMMUTABLE` / `VOUCHER_CODE_EXISTS`) atau `422` (`ValidationFailure`), tampilkan pesan error di dalam dialog agar input Owner tidak hilang.
  2. **Integrasi Checkout 1 Layar (`CheckoutPage`, `CheckoutCubit`, `CheckoutState`, `CheckoutSummaryCard`):**
     - Bagian **Kode Voucher (Opsional • Maks. 1 Kode)** di atas `CheckoutSummaryCard`: input kode (`TextCapitalization.characters`, maks `40` char) + tombol `Terapkan` (`minimumSize: Size(88, 48)`, loading indicator saat validasi; dikunci saat `isSubmitting || isValidatingVoucher`).
     - `_voucherController.text` **tidak** otomatis dikosongkan saat validasi/revalidasi gagal (`voucherFailure != null`) agar user bisa mengedit typo; hanya dibersihkan saat user men-tap `Hapus`.
     - Jika user mengetik kode voucher namun belum men-tap `Terapkan` (`_voucherController.text.trim().isNotEmpty && state.appliedVoucher == null`) lalu men-tap `Buat Pesanan`, tahan submit di `CheckoutPage` dan tampilkan pesan validasi/peringatan meminta user menekan `Terapkan` atau mengosongkan input voucher.
     - Bila voucher diterapkan: kartu ringkas hijau lembut (`surfaceBotanicalTint`) menampilkan `code`, `name`, estimasi potongan `-Rp ...`, serta tombol `Hapus` (`minimumSize: Size(44, 44)`).
     - `CheckoutSummaryCard`: menampilkan baris `Diskon Voucher (KODE)` (`-Rp ...` warna `AppColors.stateSuccess`) di atas `Total Tagihan` (`math.max(1, subtotal + shippingCost + protectivePackagingFee - discountAmount)` bila tagihan dasar `> 0`).
     - **Concurrency Guard Revalidasi Voucher:** `CheckoutState.canSubmit` wajib memeriksa `!isValidatingVoucher` pada `pickup` dan `expedition`. Saat `setFulfillmentMethod(expedition)` atau `selectAddress()`, naikkan `_voucherRequestSeq++` dan **jangan** validasi voucher sebelum `loadShippingRatesFor()` selesai (`!isLoadingRates`). Simpan snapshot `(shippingCost, protectivePackagingFee)` di `applyVoucher`/`revalidateAppliedVoucher`; jika nilainya berubah saat respons tiba, otomatis ulangi revalidasi. Jika revalidasi `ApiError`, kosongkan `appliedVoucher` (`discountAmount = 0`) sambil menampilkan `voucherFailure`.
  3. **Rekomendasi Produk Pelengkap (`StorefrontHomePage` & `StorefrontProductDetailContent`):**
     - Memastikan blok `Rekomendasi Produk Pelengkap` & `Produk Terkait & Pelengkap` teruji menavigasikan pengguna ke detail produk pelengkap.

---

## 2. Arsitektur Feature `vouchers/` & Integrasi
- **Feature Baru `mobile/lib/features/vouchers/`:**
  - `domain/voucher_entities.dart`: `VoucherDiscountType` (`fixed|percentage`), `OwnerVoucherFilter` (`all|active|inactive|expired`), `OwnerVoucher`, `VoucherUpsertInput`, `PaginatedOwnerVouchers`, `CustomerVoucherInfo`, `CheckoutVoucherValidation`.
  - `domain/vouchers_repository.dart`: `listOwnerVouchers`, `createVoucher`, `updateVoucher`, `toggleVoucher`.
  - `data/vouchers_models.dart`: parser JSON sinkron dengan `openapi.json` (`VoucherOwnerDto`, `VoucherCustomerValidationDto`, `VoucherValidationResult`, & camelCase `PaginationMeta`).
  - `data/vouchers_remote_datasource.dart` & `vouchers_repository_impl.dart`.
  - `presentation/cubit/owner_vouchers_cubit.dart`: `_reqSeq` guard, clear items saat ganti filter/search (`WARNING-1` pattern dari E3-S2b), `togglingIds` per-item guard (kirim `isActive: !voucher.isActive`), sinkronisasi filter aktif setelah create/update/toggle (hapus/skip item yang tak memenuhi filter aktif), & return `Future<AppFailure?>` untuk `VoucherFormDialog`.
  - `presentation/pages/admin_owner_vouchers_page.dart` & `presentation/widgets/voucher_form_dialog.dart`.
- **Modifikasi `cart_checkout/`:**
  - `CheckoutSubmitInput`: tambah `this.voucherCode` opsional (`String?`) ke `props`.
  - `CartCheckoutRepository` & `CartCheckoutRemoteDatasource`: tambah `validateVoucher({required String code, required int subtotal, int shippingCost = 0, int protectivePackagingFee = 0})` -> `POST /checkout/validate-voucher` (snake_case), dan kirim `'voucher_code'` pada `POST /checkout` hanya bila non-kosong.
  - `CheckoutState` & `CheckoutCubit`: tambah `appliedVoucher`, `isValidatingVoucher`, `voucherFailure`, `discountAmount`, `totalAmount` terpotong, `applyVoucher(String rawCode)`, `removeVoucher()`, `clearVoucherFailure()`, serta sinkronisasi revalidasi dengan `_voucherRequestSeq` & snapshot ongkir.
- **Router & DI (`app_router.dart`, `app.dart`, `main.dart`):**
  - `app_router.dart`: guard `if (vouchersRepository == null) AppRoutes.adminOwnerVouchers,` di `shellPaths`, daftarkan `GoRoute(path: AppRoutes.adminOwnerVouchers, ...)` dengan `onBack: () => context.canPop() ? context.pop() : context.go(AppRoutes.admin)` (terproteksi `role: owner` oleh `_guardRedirect`).
  - `app.dart` & `main.dart`: daftarkan `VouchersRepository? vouchersRepository` di `AppAuthDependencies`, teruskan `vouchersRepository: deps.vouchersRepository` di `main.dart`, dan jaga agar jalur test di `app.dart` tetap menerima `widget.vouchersRepository` yang nullable agar `shell_navigation_test.dart` tetap utuh.

---

## 3. Rencana Strict TDD & Quality Gate
- **Red -> Green -> Refactor:**
  1. `mobile/test/fixtures/vouchers_fixtures.dart`
  2. `mobile/test/unit/vouchers_models_and_repo_test.dart`
  3. `mobile/test/bloc/vouchers_and_checkout_cubits_test.dart`
  4. `mobile/test/widget/vouchers_pages_and_checkout_test.dart` (mencakup CRUD Owner, dialog error 409/422, Checkout voucher + guard belum klik Terapkan, dan tap rekomendasi produk pelengkap `StorefrontHomePage` & `StorefrontProductDetailContent`)
  5. `mobile/test/golden/vouchers_golden_test.dart` (`AdminOwnerVouchersPage` & `CheckoutPage` dengan voucher diterapkan pada `402×874 px` Light Mode) + pembaruan & inspeksi fisik PNG `mobile/test/golden/goldens/checkout_page_expedition.png` pada `cart_checkout_golden_test.dart`.
- **4-Tier Gate:** `flutter analyze` (0 issues), `flutter test` penuh, `flutter build apk --debug --android-skip-build-dependency-validation`, Golden PNG `402×874` (inspeksi fisik via `read_file`), & Adversarial Code Review `CLEAN`.

## 🖼️ Prototype Manifest (Penpot — Batch 3: Voucher Checkout Customer)
- **Page Penpot:** `v2 — Customer App` (`402 × 874 px`, Light Mode `#FFFFFF`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(porsi Owner `AdminOwnerVouchersPage` akan ditambahkan pada Batch 6 di `v2 — Mode Admin`)*
- **Daftar Board Terkait (Customer):**
  - `B3-02a — Checkout 1 Layar (Ekspedisi & Voucher)` (`24e0a147-b533-80e0-8009-0f6e4f109cd8`): kartu voucher aktif `HIJAU20 diterapkan (-Rp25.000)`, tombol `Hapus`, dan baris `Diskon Voucher (HIJAU20)` pada `Rincian Pembayaran`.
  - `B3-02b — Checkout 1 Layar (Ambil di Toko Rp0)` (`24e0a147-b533-80e0-8009-0f6ea45cc619`): state input voucher kosong + tombol `Terapkan`.

## 🖼️ Prototype Manifest (Penpot — Batch 6: Kelola Voucher Owner)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS`
- **Daftar Board & Wiring (`0 missing`):**
  - `A6-03 — Kelola Voucher Diskon (Owner)` (`24e0a147-b533-80e0-8009-0f750cf63047`): eksklusif `10` (Owner); search, filter `Semua`/`Aktif`/`Nonaktif`/`Kedaluwarsa`, kartu voucher (`HIJAU20`, `POTONG15K`, `PANENOKT`), aksi `Ubah`, `Nonaktifkan`, & `+ Tambah Voucher Baru`.


