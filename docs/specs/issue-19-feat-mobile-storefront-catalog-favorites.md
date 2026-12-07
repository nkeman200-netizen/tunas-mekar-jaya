# Tech Spec — Issue #19 (`E2-S3b`): Mobile Flutter Storefront (Home, Unified Explore, Product Detail, & Favorites)

- **Issue:** #19 (`E2-S3b`)
- **Branch:** `feature/issue-19-mobile-storefront-catalog-favorites`
- **Epik:** [e2-s3-storefront-catalog-favorites.md](../epics/e2-s3-storefront-catalog-favorites.md)
- **Kontrak API (`E2-S3a`):** 7 endpoint `/api/v1/categories`, `/api/v1/products/highlights`, `/api/v1/products`, `/api/v1/products/{idOrSlug}`, `/api/v1/favorites*` di `docs/api/openapi.json`.

## 1. Struktur Modul (`mobile/lib/features/storefront/`)
- **Domain:** `storefront_entities.dart`, `storefront_repository.dart`.
- **Data:** `storefront_models.dart`, `storefront_remote_datasource.dart`, `storefront_repository_impl.dart`.
- **Presentation Cubits:**
  - `storefront_home_cubit.dart` + `storefront_home_state.dart`
  - `storefront_explore_cubit.dart` + `storefront_explore_state.dart` (riwayat pencarian in-memory maks. 6 item, seq anti-stale search, sort & filter)
  - `storefront_detail_cubit.dart` + `storefront_detail_state.dart` (detail produk + optimistic/verified toggle favorit)
  - `customer_favorites_cubit.dart` + `customer_favorites_state.dart` (daftar favorit + hapus favorit)
- **Presentation Pages & Widgets (`< 245` baris/berkas, 0 hardcoded `Color(0x...)`):**
  - `widgets/storefront_product_card.dart` (kartu produk 2-kolom dengan harga `AppTypography.price` & badge Kemasan Protektif)
  - `widgets/storefront_filter_sheet.dart` (*Bottom Sheet* Filter: Kategori, Media Tanam, Rentang Harga Min/Maks)
  - `pages/storefront_home_page.dart` (Beranda nyata di `/home`)
  - `pages/storefront_explore_page.dart` (Eksplorasi & Pencarian terpadu di `/explore`)
  - `pages/storefront_product_detail_page.dart` (Detail Produk di `/products/:idOrSlug`)
  - `pages/customer_favorites_page.dart` (Tab Favorit nyata di `/favorites`)

## 2. Routing & RBAC (`AppRoutes` & `AppRouter`)
- Tambah `AppRoutes.explore` (`/explore`) dan `AppRoutes.productDetail` (`/products/:idOrSlug`, helper `productDetailPath(String idOrSlug)`).
- `Guest` bebas mengakses `/home`, `/explore`, `/products/:idOrSlug`; tombol Favorit, `+ Keranjang`, dan `Beli Sekarang` untuk `Guest` mengarahkan ke `AppRoutes.loginWithRedirect(...)`.
- `Admin`/`Staff` tetap terisolasi di `/admin*`.

## 3. Verifikasi & Golden Tests (`402×874 px` Light Mode)
- `mobile/test/unit/storefront_models_test.dart`
- `mobile/test/bloc/storefront_cubits_test.dart`
- `mobile/test/widget/storefront_pages_test.dart`
- `mobile/test/golden/storefront_golden_test.dart`:
  1. `storefront_home_loaded.png`
  2. `storefront_explore_loaded.png`
  3. `storefront_product_detail_loaded.png`

## 4. Prototype Manifest Penpot (`v2 — Customer App` — Baris 4 & 7)
- **Nama *Page* Penpot:** `v2 — Customer App`
- **Upgrade Board Eksisting (Baris 4):**
  - `08a — Etalase: Beranda (Customer)` (sapaan, search bar, chip kategori, grid `Tanaman Populer` & `Rekomendasi Produk Pelengkap`)
  - `08b — Etalase: Favorit (Customer)` (kartu daftar favorit vertikal + chip `[PROTOTYPE-ONLY] State Kosong`)
- **Board Baru (Baris 7, `402 × 874 px`, *Satu Frame = Satu State*):**
  - `B2-01a — Eksplorasi Katalog (Default)` & `B2-01b — Filter Katalog (Bottom Sheet)`
  - `B2-02 — Detail Produk (Biologis, Rating & Pelengkap)`
  - `B2-04 — Favorit (Kosong)`
- **Play Flow & Cakupan Wiring:** Terhubung dalam `1. Customer App (Etalase, Auth, Akun)` (**29 kabel interaksi baru Batch 2**, `0 missing`).
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(Seluruh 7 layar Batch 2 diaudit via ekspor PNG Penpot).*
