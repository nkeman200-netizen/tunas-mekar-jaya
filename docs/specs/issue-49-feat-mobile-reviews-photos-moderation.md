# Tech Spec: Mobile Flutter Ulasan Berfoto, Rating Etalase, & Moderasi Ulasan Admin (E3-S2b)

- **GitHub Issue:** #49 (`E3-S2b`, Fase 2/2 dari Epik `E3-S2` — `docs/epics/e3-s2-reviews-photos-moderation.md`)
- **Branch:** `feature/issue-49-mobile-reviews-photos-moderation`
- **Acuan:** `PRD.md` (`FR-27`, `FR-10`, `FR-23`, `RULE-11`, `RULE-13`, `DEC-21`), `ARCHITECTURE.md`, `DESIGN.md`

---

## 1. Kontrak Antarmuka & Visual (Pengganti `/prototype` Penpot)
- **Tema:** Terkunci Light Mode (`AppTheme.light`, `AppColors.canvasBg` `#FFFFFF`, `AppColors.surfaceCard` `#FFFFFF`, `AppColors.surfaceWarmPaper` `#FAFAF8`, `AppColors.surfaceBotanicalTint` `#F5F8F5`, `AppColors.borderSubtle` `#E5E5E5`, aksen bintang/peringatan memakai `AppColors.stateWarning` `#B54708` — tanpa hardcode hex di widget).
- **Viewport:** `402 × 874 px` bebas overflow & clipping; tap target minimal `44 × 48 px` pada semua tombol bintang, upload foto, hapus foto, chip filter, dan tombol moderasi.
- **Layar & Komponen:**
  1. **Kartu & Detail Produk (`StorefrontProductCard` & `StorefrontProductDetailContent`):**
     - Di `StorefrontProductCard`: tampilkan ringkasan `★ 4.9 (12)` jika `reviewCount > 0` **di baris footer `Row` yang sama** (berdampingan dengan label media/kategori + ikon protektif, tanpa menambah baris vertikal baru) agar tidak overflow pada `childAspectRatio: 0.76`.
     - Di `StorefrontProductDetailContent`: tampilkan ringkasan rating (`★ 4.9 • 12 ulasan`) di dekat judul/stok, lalu bagian **Ulasan Pembeli** (sebaran bintang `5..1` + maks. 3 ulasan terbaru + foto thumbnail + tombol **"Lihat Semua Ulasan"** menuju `/products/:idOrSlug/reviews`; callback `onViewAllReviews` bersifat opsional).
  2. **`ProductReviewsPage` (`/products/:idOrSlug/reviews`):**
     - AppBar "Ulasan Produk", filter chip (`Semua`, `Dengan Foto`, bintang `5`..`1`), 5 UI states (`Loading Skeleton`, `Error + Coba Lagi`, `Empty`, `Populated + Muat Lebih Banyak`), serta modal pratinjau foto saat thumbnail diketuk. Setiap `Image.network` memakai `AppConfig.resolveMediaUrl` + `errorBuilder`.
  3. **`WriteReviewPage` (`/orders/:orderId/items/:itemId/review`):**
     - Menerima `OrderItemSummary?` opsional dari `state.extra` (fallback aman nama item & auto-fetch detail pesanan via `ordersRepository` bila tersedia agar tahan deep-link).
     - Pemilih **1–5 Bintang** interaktif (`48×48`), input **Komentar** opsional (`maxLength: 1000`, validasi trim `<= 1000` char), bagian **Foto Testimoni (Maks. 3 Foto, <= 2 MB/foto)** dengan tombol `+ Galeri` & `+ Kamera`, preview thumbnail (`Image.file` dengan `errorBuilder`) + tombol hapus (`44×44`), validasi klien `0 < sizeBytes <= 2097152` + format JPG/PNG/WebP sebelum submit, serta tombol **Kirim Ulasan**.
  4. **Detail Pesanan Customer (`CustomerOrderDetailPage` & `OrderDetailItemsAndCostSection`):**
     - Callback `onWriteReview` bersifat opsional agar backward-compatible. Jika `order.status == 'completed'`: setiap item menampilkan tombol **"Tulis Ulasan"** (`item.review == null`) atau status **"Sudah Diulas • ★ X"** (`item.review != null`). Setelah `WriteReviewPage` kembali dengan `true`/`OrderItemReview`, detail pesanan memuat ulang state.
  5. **`AdminReviewsPage` (`/admin/reviews`):**
     - Dapat diakses oleh `Staff` & `Owner`. Menampilkan search bar `q` (maks `100` char — komentar, produk, kode order, pembeli), filter chip (`Semua`, `Tampil`, `Disembunyikan`), daftar `AdminReviewCard` lengkap dengan status moderasi & alasan, serta tombol **"Sembunyikan"** / **"Tampilkan Lagi"** **eksklusif `Owner`** (`isOwner == true`, dialog `hidden_reason` melakukan collapse whitespace dan validasi `5..255` karakter saat menyembunyikan).
- **Prototype Manifest Penpot (Bagian Etalase Publik — Batch 2 di `v2 — Customer App`):**
  - `B2-02 — Detail Produk (Biologis, Rating & Pelengkap)` (ringkasan rating & ulasan terbaru + tautan `Lihat Semua Ulasan`) dan `B2-03 — Ulasan Produk (Filter Foto & Bintang)` (strip filter `Semua`, `Dengan Foto`, `★ 5`..`★ 3`, penyamaran nama pembeli bebas PII, dan thumbnail foto testimoni).
  - Status bagian etalase publik: `✅ VISUAL CONTRACT: PASS` *(Diaudit via ekspor PNG Penpot; layar `WriteReviewPage` & `AdminReviewsPage` menyusul di Batch 4 & Batch 6).*

---

## 2. Arsitektur Feature `reviews/` & Integrasi (Hasil Adversarial Plan Review)
- **Domain:** `reviews_entities.dart`, `reviews_repository.dart`, `review_photo_picker_service.dart`.
- **Data:** `reviews_models.dart` (parsing camelCase `meta`: `page`, `perPage`, `total`, `totalPages`), `reviews_remote_datasource.dart` (`FormData` menggunakan `MapEntry('images[]', multipartFile)` ketika ada foto; `application/json` ketika tanpa foto), `reviews_repository_impl.dart`, `device_review_photo_picker_service.dart` (memanfaatkan `image_picker` dengan `maxWidth: 1600, maxHeight: 1600, imageQuality: 82`, validasi `0 < sizeBytes <= 2097152` & ekstensi `.jpg/.jpeg/.png/.webp`).
- **Core Networking & Routing:**
  - `AppConfig.resolveMediaUrl(String? rawUrl, {String? baseUrl})`: resolve path `/uploads/...` ke root host `AppConfig.apiBaseUrl` memakai `Uri.parse(...).resolve(...)`, menolak skema selain `http`/`https` dan protocol-relative `//`.
  - `AuthInterceptor._retryWithToken`: clone `FormData` (`(options.data as FormData).clone()`) agar retry `401 TOKEN_EXPIRED` pada upload foto ulasan tidak melempar `StateError`.
  - `app_router.dart`: guard `if (reviewsRepository == null) AppRoutes.adminReviews,` di `shellPaths`; daftarkan `AppRoutes.productReviews` di atas `AppRoutes.productDetail`, dan `AppRoutes.customerWriteReview` di atas `AppRoutes.customerOrderDetail`.
  - `redirect_sanitizer.dart`: tambahkan whitelist regex `^/products/[a-zA-Z0-9_-]+/reviews$` dan `^/orders/[1-9]\d{0,17}/items/[1-9]\d{0,17}/review$`.
- **Presentation (`Cubit`):**
  - `ProductReviewsCubit`: sequence guard `_reqSeq` pada `load` maupun `loadMore`, deduplikasi pagination ID, filter `rating` & `withPhotos`.
  - `WriteReviewCubit`: rating `1..5`, `comment` (maks `1000` char), `photos` (maks `3`, `0 < sizeBytes <= 2097152`), double-submit guard.
  - `AdminReviewsCubit`: sequence guard `_reqSeq`, filter `AdminReviewVisibilityFilter` (`all|visible|hidden`), search `q` (`<= 100` char), per-item `moderatingIds` guard, dan sinkronisasi daftar bila item keluar dari filter `visible`/`hidden` setelah moderasi.
- **Backward Compatibility:** Field baru di `StorefrontProduct` (`ratingAvg`, `reviewCount`), `StorefrontProductDetail` (`ratingBreakdown`, `recentReviews`), & `OrderItemSummary` (`review`) diberi default opsional; `StorefrontProduct.copyWith` dan `StorefrontProductDetail.copyWith` wajib mempertahankan seluruh field ulasan saat `toggleFavorite()`.

---

## 3. Rencana Strict TDD & Quality Gate
- **Red -> Green -> Refactor:**
  1. `mobile/test/fixtures/reviews_fixtures.dart`
  2. `mobile/test/unit/reviews_models_and_repo_test.dart`
  3. `mobile/test/bloc/reviews_cubits_test.dart`
  4. `mobile/test/widget/reviews_pages_and_rbac_test.dart`
  5. `mobile/test/golden/admin_and_write_review_golden_test.dart` (`402 × 874 px` Light Mode + inspeksi fisik PNG via `read_file`).
- **4-Tier Gate:** `flutter analyze` (0 issues), `flutter test`, `flutter build apk --debug --android-skip-build-dependency-validation`, Golden PNG `402×874`, & Adversarial Code Review `CLEAN`.

## 🖼️ Prototype Manifest (Penpot — Batch 4: Tulis Ulasan Customer)
- **Page Penpot:** `v2 — Customer App` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(porsi Admin `A6-01` ditambahkan di Batch 6 pada `v2 — Mode Admin`)*
- **Daftar Board & Wiring (`0 missing`):**
  - `B4-04 — Tulis Ulasan Berfoto (Maks 3 Foto)` (`24e0a147-b533-80e0-8009-0f7214b359b3`): rating 5 bintang, komentar 500 char, unggah maks 3 foto (`+ Galeri` / `+ Kamera`), terhubung dari `08c` & `B4-02`, submit `Kirim Ulasan` -> `B2-03`.

## 🖼️ Prototype Manifest (Penpot — Batch 6: Moderasi Ulasan Admin/Owner)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS`
- **Daftar Board & Wiring (`0 missing`):**
  - `A6-01 — Pantau & Moderasi Ulasan` (`24e0a147-b533-80e0-8009-0f74d4f69182`): masuk dari `09` (Staff — read-only) & `10` (Owner — moderasi); filter `Semua`/`Tampil`/`Disembunyikan`/`Berfoto`, kartu ulasan berfoto & aksi `Sembunyikan Ulasan (Owner)` / `Tampilkan Kembali (Owner)`.


