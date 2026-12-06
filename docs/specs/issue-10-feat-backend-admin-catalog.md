# TECH SPEC — Issue #10: Backend REST API Admin Katalog, Stok, Kategori, Upload Foto, & Soft Delete (`E2-S1a`)

> **Branch:** `feature/issue-10-backend-admin-catalog` (base: `main`)  
> **Prasasti Epik:** [e2-s1-admin-catalog-management.md](../epics/e2-s1-admin-catalog-management.md)  
> **Cakupan PRD:** `FR-22`, `RULE-11`, `RULE-12`, `RULE-15`

---

## 1. Keputusan Arsitektur Terkunci
1. **Zero Migrasi Baru:** Memanfaatkan tabel eksisting `categories`, `products` (`SoftDeletes` aktif), dan `product_images` yang telah diverifikasi via `MCP MySQL` (`mysql_describe_table`).
2. **RBAC Filter:** Semua rute di bawah `/api/v1/admin/categories*` dan `/api/v1/admin/products*` memakai filter `['auth', 'role:staff,owner']` (ditambah `ratelimit` pada endpoint mutasi & upload).
3. **Strict JSON & Type Safety:** Mengadopsi helper sanitasi/validasi JSON ketat (`AdminJsonRequestTrait`) pada seluruh endpoint JSON mutasi dengan strict type guard (`bool`, `int`, `string`, `nullableString`), menolak payload non-object (`400 BAD_REQUEST` — seragam dengan `AuthController` & `openapi.json`), dan memaksa casting ketat pada DTO (`CategoryDto`, `ProductImageDto`, `ProductDto`) karena MySQLi `numberNative = false`.
4. **Abstraksi Storage Media (`ProductImageStorageInterface`):**
   - Produksi: `LocalProductImageStorage` menyimpan file ke `FCPATH . 'uploads/products/'` dengan nama `<32-hex>.<ext>` dan mengembalikan URL relatif `/uploads/products/<filename>`.
   - Pengujian: `ProductImageStorageInterface` dapat di-inject fake/temp directory di PHPUnit (`UploadedFile(..., test: true)`) agar deterministik dan 0 sampah file di `public/uploads/`.
   - Validasi ketat: ukuran `<= 2097152` bytes (2 MB), `finfo` MIME hanya `image/jpeg`, `image/png`, `image/webp`, verifikasi struktural `getimagesize()` (dimensi `<= 6000x6000` px & tipe cocok), serta guard regex `^/uploads/products/[0-9a-f]{32}\.(jpg|png|webp)$` + `realpath()` pada `delete()`.
   - Proteksi direktori: `backend/public/uploads/products/.htaccess` (`Options -Indexes`, nonaktifkan script handler) dan `.gitignore` untuk file hasil unggah.
5. **Slug Unik Global (Immutable saat `PUT`):**
   - Utilitas `CatalogSlugGenerator` mengubah nama ke lowercase ASCII kebab-case dengan fallback `'kategori'` / `'produk'` bila kosong, dan operasi `INSERT` dibungkus retry loop (maks. 5x) menangkap `DatabaseException` `1062` (`uq_*_slug`). Pada `PUT`, `slug` dipertahankan *immutable* agar URL katalog tidak berubah.
6. **Concurrency, Query Builder Soft-Delete, & Anti N+1:**
   - **Upload Foto / Set Primary / Delete Foto:** Dibungkus DB transaction + `SELECT id FROM products WHERE id = ? FOR UPDATE`. Urutan upload: lock -> cek non-arsip -> cek kuota `< 5` -> simpan file fisik -> insert DB (`is_primary = 1` jika foto pertama, `sort_order = MAX + 1`) -> commit (hapus file fisik pada catch). Hapus foto memverifikasi `product_id` (anti-IDOR), mempromosikan `ORDER BY sort_order ASC, id ASC LIMIT 1`, dan melakukan cleanup file pasca-commit.
   - **Arsip (*Soft Delete*) & Restore:** Menggunakan Query Builder `$db->table('products')->where('id', $id)->update(...)` secara eksplisit di bawah transaksi + `FOR UPDATE` (menghindari bypass `$protectFields` CI4 pada `deleted_at`).
   - **Hapus Kategori:** Kunci `SELECT id FROM categories WHERE id = ? FOR UPDATE`, cek produk (`withDeleted()`), dan tangkap error `1451` fallback -> `409 CATEGORY_IN_USE`.
   - **Listing Anti N+1 & Aman:** `GET /admin/categories` memakai agregasi kompatibel `ONLY_FULL_GROUP_BY`; `GET /admin/products` (default `status=all`) memakai `escapeLikeString` (`ESCAPE '!'`, max 100 char) + `LEFT JOIN categories` + batch `whereIn product_images` (tepat 3 query konstan).
   - **Rate Limiting:** Bucket eksplisit `ratelimit:30,60,admin_catalog_write` & `ratelimit:20,60,admin_catalog_upload`.
   - **OpenAPI Error Enum:** Menambahkan `CATEGORY_IN_USE`, `PRODUCT_ARCHIVED`, `PRODUCT_NOT_ARCHIVED`, `IMAGE_LIMIT_EXCEEDED` ke `ErrorResponse.properties.code.enum`.

---

## 2. Daftar 14 Endpoint & Kontrak Respons (`docs/api/openapi.json`)
| Method | Path | Status | Ringkasan |
| :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/admin/categories` | `200` | Daftar kategori + `product_count` & `archived_product_count` (1 query agregasi, 0 N+1) |
| `POST` | `/api/v1/admin/categories` | `201` | Buat kategori (`name`, `description?`, `is_active?`) |
| `PUT` | `/api/v1/admin/categories/{id}` | `200` | Update kategori (`name`, `description?`, `is_active?`) |
| `DELETE` | `/api/v1/admin/categories/{id}` | `200` / `409` | Hapus kategori bila 0 produk merujuk |
| `GET` | `/api/v1/admin/products` | `200` | Paginated (`page`, `per_page`, `search`, `category_id`, `status`, `low_stock`) + batch `category` & `images` |
| `GET` | `/api/v1/admin/products/{id}` | `200` | Detail produk (termasuk arsip) + `category` + `images` |
| `POST` | `/api/v1/admin/products` | `201` | Tambah produk lengkap + spesifikasi biologis & `butuh_kemasan_protektif` |
| `PUT` | `/api/v1/admin/products/{id}` | `200` | Perbarui produk aktif/nonaktif (409 bila arsip) |
| `PATCH` | `/api/v1/admin/products/{id}/stock` | `200` | Update stok (`stock: int >= 0`) secara atomik |
| `DELETE` | `/api/v1/admin/products/{id}` | `200` | Soft delete / arsipkan produk (`RULE-12`) |
| `POST` | `/api/v1/admin/products/{id}/restore` | `200` | Pulihkan produk dari arsip |
| `POST` | `/api/v1/admin/products/{id}/images` | `201` | Upload 1 foto (`multipart/form-data`: `image`, `is_primary?`) |
| `PATCH` | `/api/v1/admin/products/{id}/images/{imageId}/primary` | `200` | Jadikan foto sebagai foto utama |
| `DELETE` | `/api/v1/admin/products/{id}/images/{imageId}` | `200` | Hapus foto + auto-promote foto utama berikutnya |

---

## 3. Rencana Implementasi Bottom-Up (Strict TDD)
1. **Red Phase (Tests dulu):**
   - `backend/tests/unit/AdminCatalogSlugAndStorageTest.php`
   - `backend/tests/feature/AdminCategoryApiTest.php`
   - `backend/tests/feature/AdminProductApiTest.php`
   - `backend/tests/feature/AdminProductImageApiTest.php`
2. **Green Phase (Lapisan 0 → 3):**
   - Lapisan 0: DTO (`CategoryDto`, `ProductImageDto`, `ProductDto`), `CatalogSlugGenerator`, `ProductImageStorageInterface`, `LocalProductImageStorage`.
   - Lapisan 1: Services (`AdminCategoryService`, `AdminProductService`, `AdminProductImageService`).
   - Lapisan 2: Validation (`AdminCategoryValidationRules`, `AdminProductValidationRules`) + `AdminJsonRequestTrait` + `Services.php` + `Routes.php`.
   - Lapisan 3: Controllers (`AdminCategoryController`, `AdminProductController`, `AdminProductImageController`) + `docs/api/openapi.json`.
3. **Verifikasi & Adversarial Review 3-Lensa:**
   - `php -l` 0 errors, `composer test` 100% pass, `api_linter.py` 0 Errors, `breaking_change_detector.py` 0 Breaking Changes vs `main`.
