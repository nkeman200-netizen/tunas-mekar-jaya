# Tech Spec — Issue #18 (`E2-S3a`): Backend Public Storefront Catalog, Search/Filter/Sort, Product Detail, & Customer Favorites

- **Issue:** #18 (`E2-S3a`)
- **Branch:** `feature/issue-18-backend-storefront-catalog-favorites`
- **Epik:** [e2-s3-storefront-catalog-favorites.md](../epics/e2-s3-storefront-catalog-favorites.md)
- **Migrasi Baru:** `backend/app/Database/Migrations/2026-12-07-000009_CreateFavoritesTable.php` (`favorites`: `id BIGINT UNSIGNED PK AI`, `user_id BIGINT UNSIGNED FK users.id CASCADE`, `product_id BIGINT UNSIGNED FK products.id CASCADE`, `created_at DATETIME`, `UNIQUE KEY uq_favorites_user_product (user_id, product_id)`, `KEY idx_favorites_product_id (product_id)`).

## 1. Kontrak Endpoint & RBAC

| Method | Path | Filter | Status |
| :--- | :--- | :--- | :---: |
| `GET` | `/api/v1/categories` | Publik | `200` |
| `GET` | `/api/v1/products/highlights` | Publik | `200` |
| `GET` | `/api/v1/products` | Publik | `200` |
| `GET` | `/api/v1/products/(:segment)` | Publik *(optional JWT untuk `is_favorited`)* | `200` / `404` |
| `GET` | `/api/v1/favorites` | `['auth', 'role:customer']` | `200` |
| `POST` | `/api/v1/favorites/(:num)` | `['auth', 'role:customer', 'ratelimit:60,60,favorites_write']` | `201` / `200` |
| `DELETE` | `/api/v1/favorites/(:num)` | `['auth', 'role:customer', 'ratelimit:60,60,favorites_write']` | `200` |

## 2. Desain Lapisan & Aturan Defensif
- **`StorefrontCatalogService`:**
  - `listActiveCategories()`: kategori `is_active = 1` beserta `product_count` (hanya produk `deleted_at IS NULL AND is_active = 1`), urut `name ASC`.
  - `getHighlights()`: mengembalikan `categories` aktif, `popular_products` (maks. 6, urut jumlah favorit DESC + `id DESC`), `latest_products` (maks. 6, urut `created_at DESC, id DESC`), `complementary_products` (maks. 6, kategori media tanam/pupuk/pot atau non-kemasan protektif), `popular_keywords` (dari nama kategori/produk populer maks. 6 string), dan `growing_medium_options` (daftar distinct `growing_medium` non-kosong dari produk aktif untuk *Bottom Sheet* Filter).
  - `listProducts(array $filters, ?int $customerUserId = null)`:
    - Filter wajib: `p.deleted_at IS NULL AND p.is_active = 1 AND c.is_active = 1`.
    - Query params: `page` (`1..100000`), `per_page` (`1..50`, default `20`), `search` (wildcard escape aman tanpa double-escape), `category_id` (int > 0), `growing_medium` (string), `min_price` (>= 0), `max_price` (>= 0, validasi `min_price <= max_price` -> `422`), `sort` (`latest|popular|price_asc|price_desc`, selain itu -> `422`).
    - Batch `product_images` via `whereIn` + batch `favorites` untuk `$customerUserId` bila tersedia -> `<= 3` query SQL.
  - `getProductDetail(string $idOrSlug, ?int $customerUserId = null)`:
    - Lookup berdasarkan `p.id` jika murni digit positif atau `p.slug` selain itu, wajib `p.deleted_at IS NULL AND p.is_active = 1 AND c.is_active = 1` (jika tidak ada -> `404 NOT_FOUND`).
    - Sertakan `images` lengkap, `is_favorited` (`bool`), `favorite_count` (`int`), `related_products` (maks. 4 produk aktif lain di kategori sama atau produk pelengkap).
- **`CustomerFavoriteService`:**
  - `listFavorites(int $userId, int $page, int $perPage)`: daftar produk aktif yang difavoritkan user (`p.deleted_at IS NULL AND p.is_active = 1`), urut `f.created_at DESC, f.id DESC`, batch gambar via `whereIn`.
  - `addFavorite(int $userId, int $productId)`: validasi produk aktif & tidak terarsip (`404` bila tidak ada/arsip/nonaktif), lalu insert idempoten (`created: true/false` -> HTTP `201`/`200`).
  - `removeFavorite(int $userId, int $productId)`: hapus baris `(user_id, product_id)` secara idempoten (`200`).
- **Optional JWT pada Detail Produk:** `StorefrontProductController::show()` dapat membaca `Authorization: Bearer ...` opsional (jika valid & role `customer`, isi `is_favorited` akurat; jika tidak ada/invalid, perlakukan sebagai `Guest` `is_favorited: false` tanpa menolak akses publik!).
