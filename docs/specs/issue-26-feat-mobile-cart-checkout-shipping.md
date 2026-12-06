# [TECH SPEC] [FEAT] Issue #26: Mobile Flutter Keranjang Parsial, Koneksi Detail Produk, & Checkout 1 Layar + Cek Ongkir (`E2-S4b`)
- **Target GitHub Issue:** #26
- **Branch Terkait:** `feature/issue-26-mobile-cart-checkout-shipping`
- **Traceability (`PRD.md`):** `[Covers: FR-12, FR-13, FR-14, FR-15, RULE-3, RULE-4, RULE-5, RULE-6, RULE-15]`
- **Arsip Permanen:** `docs/specs/issue-26-feat-mobile-cart-checkout-shipping.md`

## 1. Keputusan Arsitektur (Otonom — Saran Mentor + Hasil Adversarial Plan Review)
1. **DI Opsional Pola `storefrontRepository?` + Null-Safe `CartCubit?` (Anti-Regresi Tes Eksisting):**
   - `cartCheckoutRepository` dan `addressRepository` di `TunasMekarJayaApp` & `AppRouter.create` bersifat **opsional/nullable (`CartCheckoutRepository?`)** agar tes eksisting (`shell_navigation_test.dart`, `auth_and_shell_golden_test.dart`) tetap 100% hijau tanpa memicu Dio network call. `AppAuthDependencies.create()` wajib mengisinya untuk `main.dart`.
   - `CustomerShellPage` membaca `CartCubit?` secara null-safe; ketika badge `0` / `null` / non-customer, ikon keranjang tetap identik tanpa badge agar golden PNG lama terjaga.
   - `TunasMekarJayaApp` men-trigger `cartCubit.loadCart()` baik saat transisi login (`BlocListener`) maupun saat cold-start `AuthSessionAuthenticated(customer)` di `initState`, serta `cartCubit.reset()` saat logout / `Guest` / non-customer.
2. **DTO Terpisah `OrderShippingAddress` (Zero Crash `UserAddressModel`):**
   - `OrderDto.shipping_address` tidak memakai `UserAddressModel.fromJson` (karena tidak punya `id`/`is_default`/`created_at`/`updated_at`), melainkan model mandiri `OrderShippingAddress` + `OrderShippingAddressModel` sesuai `backend/app/DTO/OrderDto.php`.
3. **Request Sequence Guard (`CheckoutCubit`) & Per-Item Guard (`CartCubit`):**
   - `CheckoutCubit` menggunakan monotonic `_shippingRequestSeq` untuk membuang hasil `calculateShippingRates()` yang datang terlambat setelah user ganti alamat atau berpindah ke `Ambil di Toko`.
   - Saat mode `expedition` belum berhasil memuat tarif ongkir, baris Biaya Kemasan Protektif wajib menampilkan `"Menunggu ongkir"` (JANGAN tampilkan `Rp0` palsu).
   - Pada `CartPage`, bila `!item.isAvailable` (termasuk `stock < quantity`), checkbox pilih dan tombol `+` dikunci, **tetapi tombol `-` (jika `quantity > 1`) dan tombol `Hapus` tetap aktif** agar customer dapat menurunkan kuantitas ke jumlah yang tersedia.
4. **Routing & Redirect Guard `/checkout` (`[DECISION]` Saran Mentor):**
   - `/checkout` wajib masuk `_isCustomerProtectedPath` (blokir `Guest`, `Staff`, `Owner`), tetapi **tidak** masuk whitelist `redirect_sanitizer.dart` agar post-login tidak mendarat di `/checkout` tanpa `CheckoutArgs`.
   - `GoRoute(path: AppRoutes.checkout, redirect: ...)` mengecek `state.extra is! CheckoutArgs` dan mengarahkan ke `/cart` pada level router (bukan `setState` di dalam `builder`).
   - Pasca-`Tambah Alamat` dari `CheckoutPage`, `await context.push(AppRoutes.accountAddressesNew)` memicu `checkoutCubit.reloadAddresses()`.
5. **`[DECISION]` Quantity `Beli Sekarang` & Badge App Bar:**
   - Tombol `Beli Sekarang` pada `StorefrontProductDetailPage` membuka `/checkout` dengan `CheckoutArgs.buyNow(product: product, quantity: 1)` tanpa menyentuh isi keranjang.
   - Badge ikon Keranjang di App Bar menampilkan `total_quantity` (total unit produk di keranjang) dari `CartDto`.
   - Setelah pesanan sukses (`OrderCreatedPage`), navigasi menggunakan `context.go(...)` agar stack `/checkout` bersih dan siap disambungkan ke Midtrans Snap di `E2-S5`.

## 🎨 Kontrak Antarmuka (Input Wajib Visual & Golden Gate)
1. **Daftar Field Data yang Sah Tampil:**
   - **CartPage:** Daftar item (`product_image_url`, `product_name`, `unit_price`, status ketersediaan hanya jika `!is_available`, checkbox parsial, stepper `-`/`+`, hapus, `line_subtotal`), footer (`Pilih Semua`, total item terpilih, `subtotal` terpilih `tabularFigures`, CTA `Checkout (N)`).
   - **CheckoutPage:** Segmented toggle `Pengiriman Ekspedisi` vs `Ambil di Toko` (tanpa COD), bagian Alamat (Ekspedisi) + `Ubah` / `Tambah Alamat`, daftar item (penanda fungsional `"Butuh Kemasan Protektif"` hanya jika `butuh_kemasan_protektif == true`), bagian Kurir (Ekspedisi) + `Pilih / Ubah Kurir`, `handling_notes` maks. 255 karakter (dengan info catatan alamat default bila kosong), rincian biaya (`Subtotal Produk`, `Ongkos Kirim`, `Biaya Kemasan Protektif`, `Total Tagihan` seluruhnya `FontFeature.tabularFigures()`), dan tombol CTA `Buat Pesanan` (`#000000`).
2. **Daftar Tombol Aksi & Endpoint Tujuan:**
   - `+ Keranjang` -> `POST /api/v1/cart/items` (`CartCubit.addItem`)
   - `Beli Sekarang` -> `context.push(AppRoutes.checkout, extra: CheckoutArgs.buyNow(...))`
   - Cart stepper/hapus -> `PUT /api/v1/cart/items/{id}`, `DELETE /api/v1/cart/items/{id}`
   - Checkout cek ongkir -> `AddressRepository.listAddresses()`, `POST /api/v1/shipping/rates`
   - Checkout submit -> `POST /api/v1/checkout`
3. **5 State Wajib (`DESIGN.md`):** Default/Populated, Loading (progress + double-submit lock), Empty (keranjang kosong / alamat kosong), Error (retry / muat ulang ongkir / error banner), Focus/Disabled.
4. **Visual Scope Lock:** Nol `Color(0xFF...)` hardcoded, `ThemeMode.light` terkunci, nol emoji/badge AI-Slop (`RULE-15`), `FontFeature.tabularFigures()` pada harga, touch target `>= 44 px`.
