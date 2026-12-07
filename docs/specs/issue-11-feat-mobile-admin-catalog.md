# TECH SPEC — Issue #11: Mobile Flutter Mode Admin Katalog, Stok, Kategori, Upload Foto, & Arsip/Restore (`E2-S1b`)

> **Branch:** `feature/issue-11-mobile-admin-catalog`  
> **Prasasti Epik:** [e2-s1-admin-catalog-management.md](../epics/e2-s1-admin-catalog-management.md)  
> **Cakupan PRD:** `FR-22`, `RULE-11`, `RULE-12`, `RULE-15`  
> **Kontrak Backend:** [openapi.json](../api/openapi.json) (`E2-S1a`, Issue #10)

---

## 1. Struktur Modul Feature-First (`mobile/lib/features/admin_catalog/`)
- **Domain:**
  - `admin_category.dart`, `admin_product_image.dart`, `admin_product.dart`, `admin_paginated_products.dart`, `admin_product_upsert_input.dart`
  - `admin_catalog_repository.dart`, `product_image_picker_service.dart` (`PickedImageFile`)
- **Data:**
  - `admin_category_model.dart`, `admin_product_image_model.dart`, `admin_product_model.dart`
  - `admin_catalog_remote_datasource.dart` (14 endpoint `/admin/categories*` & `/admin/products*`, `FormData.fromFile` untuk upload `multipart/form-data`)
  - `admin_catalog_repository_impl.dart` (via `guardApiCall`)
  - `device_product_image_picker_service.dart` (wrapper `image_picker` dengan `maxWidth: 1600`, `imageQuality: 82`)
- **Presentation (`BLoC/Cubit` & Modular Widgets `< 250` baris):**
  - `cubit/admin_category_state.dart`, `admin_category_cubit.dart`
  - `cubit/admin_catalog_list_state.dart`, `admin_catalog_list_cubit.dart` (monotonic sequence counter anti stale filter/search + loadMore pagination + quick stock update + archive/restore)
  - `cubit/admin_product_form_state.dart`, `admin_product_form_cubit.dart` (create/edit, load categories & detail, upload/setPrimary/delete image, guard produk arsip `409 PRODUCT_ARCHIVED`)
  - `widgets/admin_product_card.dart`, `admin_stock_dialog.dart`, `admin_category_dialog.dart`, `admin_product_form_fields.dart`, `admin_product_gallery_section.dart`
  - `pages/admin_catalog_page.dart`, `admin_category_list_page.dart`, `admin_product_form_page.dart`

## 2. Routing & DI (`AppRouter`, `app.dart`, `main.dart`)
- Rute baru di `AppRoutes`:
  - `adminCatalog` (`/admin/catalog`) ➔ `AdminCatalogPage`
  - `adminCatalogCategories` (`/admin/catalog/categories`) ➔ `AdminCategoryListPage`
  - `adminCatalogNew` (`/admin/catalog/new`) ➔ `AdminProductFormPage(isEditMode: false)`
  - `adminCatalogEdit` (`/admin/catalog/:id/edit`) ➔ `AdminProductFormPage(isEditMode: true, editProductId: id)`
- Seluruhnya diawali `/admin`, sehingga otomatis diproteksi RBAC `Staff`/`Owner` oleh `AppRouter._guardRedirect`.
- `AppAuthDependencies.create()` membuat `adminCatalogRepository` memakai `dioClient.dio` ber-`AuthInterceptor` dan meneruskannya dari `main.dart` ➔ `TunasMekarJayaApp` ➔ `AppRouter.create` (0 bypass `AuthInterceptor`, 0 resource leak).

## 3. Wireframe Kontrak Internal & Golden Tests (`402 × 874 px` Light Mode)
1. `admin_catalog_loaded.png`: AppBar `Katalog & Stok` (+ tombol `Kategori`), kolom pencarian, filter chips (`Semua | Aktif | Nonaktif | Arsip` + `Stok Menipis`), kartu produk (thumbnail, badge `Stok Menipis` / `Kemasan Protektif` / `Diarsipkan`, harga & stok *tabularFigures*, tombol `Stok`, `Ubah`, `Arsipkan`/`Pulihkan`), dan CTA bawah `+ Tambah Produk`.
2. `admin_category_list_loaded.png`: AppBar `Kelola Kategori`, kartu kategori dengan jumlah produk aktif/arsip *tabularFigures* dan tombol `Ubah`/`Hapus`, plus CTA `+ Tambah Kategori`.
3. `admin_product_form_edit.png`: Form tambah/edit produk dengan field Nama, Dropdown Kategori, Harga, Stok, Berat Gram, Spesifikasi Biologis, Switch `Butuh Kemasan Protektif` & `Aktif`, serta Galeri Foto (`X / 5` + tombol `Kamera` & `Galeri`).

## 4. Rencana Strict TDD
- **Red Phase:** `test/fixtures/admin_catalog_fixtures.dart`, `test/unit/admin_catalog_models_test.dart`, `test/bloc/admin_catalog_cubits_test.dart`, `test/widget/admin_catalog_pages_test.dart`.
- **Green Phase:** Domain ➔ Data ➔ Cubits ➔ Modular Widgets & Pages ➔ Router/DI wiring.
- **Visual & Review:** `test/golden/admin_catalog_golden_test.dart` (3 Golden PNG diinspeksi via `read_file`), `flutter analyze` (0 issues), `flutter test` (100% pass), `flutter build bundle` (Exit 0), dan Adversarial Code Review 3-Lensa.

## 🖼️ Prototype Manifest (Penpot — Batch 5: Admin Katalog & Stok)
- **Page Penpot:** `v2 — Mode Admin` (`402 × 874 px`, Light Mode `#FFFFFF`, token `DESIGN.md`)
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` (Audit PNG via `penpot/export_shape` + inspeksi fisik `read_file`)
- **Daftar Board & Wiring (`0 missing`):**
  - `A5-02 — Kelola Katalog & Stok` (`24e0a147-b533-80e0-8009-0f73863a8ae4`): masuk dari `09` (Staff), `10` (Owner), & `A5-01`; chip filter, aksi `Ubah Stok`/`Edit Produk`/`Arsipkan` Soft Delete, tombol `Kategori` -> `A5-03`, `+ Tambah Produk Baru` -> `A5-04`.
  - `A5-03 — Kelola Kategori Produk` (`24e0a147-b533-80e0-8009-0f73b1ffb664`): 6 kategori florikultura + guard integritas relasi.
  - `A5-04 — Form Produk & Spesifikasi Biologis` (`24e0a147-b533-80e0-8009-0f73b5135487`): field harga/stok/berat, toggle `Butuh Kemasan Protektif`, dan spesifikasi biologis lengkap (`Ukuran Pot`, `Kondisi Daun`, `Media Tanam`, `Tips Perawatan`).

