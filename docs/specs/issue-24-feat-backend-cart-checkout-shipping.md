# Tech Spec — Issue #24: Backend API Keranjang Parsial, Cek Ongkir RajaOngkir V2, & Checkout 1 Layar (`E2-S4a`)

## 1. Tujuan & Keputusan Arsitektur Kunci (Otonom — Saran Mentor)
1. **Skema `orders` & `order_items` *Future-Proof* Epik 2:** Menyiapkan kolom lengkap di 1 migrasi (`status`, `payment_status`, `refund_status`, `snap_token`, `snap_redirect_url`, `midtrans_transaction_id`, `payment_type`, `tracking_number`, `expires_at`, `stock_restored_at`, `cancellation_*`, plus snapshot alamat penerima & item produk) agar `E2-S5`–`E2-S8` tidak memerlukan `ALTER TABLE` berulang dan histori transaksi kebal mutasi katalog/alamat.
2. **Abstraksi `ShippingRateGatewayInterface` + `RajaOngkirShippingRateGateway`:** Selaras pola `RegionGatewayInterface`, memanggil RajaOngkir Komerce API V2 (`POST /calculate/district/domestic-cost`, form-encoded `origin`, `destination`, `weight`, `courier`) dengan injeksi `FakeShippingRateGateway` di PHPUnit agar 100% deterministik & hemat kuota Free Tier.
3. **Zero Client-Trust & Anti-Deadlock Stock Reservation:**
   - Saat `POST /api/v1/checkout`, semua item diselesaikan dari DB (`cart_items` milik user untuk `mode=cart` atau `product_id` untuk `mode=buy_now`).
   - Produk dikunci dengan `SELECT ... FROM products WHERE id IN (...) ORDER BY id ASC FOR UPDATE` di dalam `$db->transStart()`/`$db->transComplete()` untuk mencegah *overselling* & *deadlock*.
   - Untuk `fulfillment_method=expedition`, ongkir kurir diverifikasi ulang terhadap `ShippingRateGatewayInterface` berdasarkan `origin_subdistrict_id` (`store_settings`), `destination_subdistrict_id` (`user_addresses` milik user), `total_weight_grams`, dan `courier_code`+`courier_service` sehingga client tidak pernah bisa memalsukan ongkir.
   - `protective_packaging_fee = store_settings.protective_packaging_fee * SUM(qty item dengan butuh_kemasan_protektif = 1)` untuk `expedition`, dan `0` untuk `pickup`.
   - Mode `cart` hanya menghapus `cart_item_ids` yang dipilih; mode `buy_now` tidak menyentuh `cart_items`.

## 2. Kontrak Endpoint (`/api/v1/*` — Eksklusif `role:customer`)
- `GET /api/v1/cart` → `{ items: [...], total_quantity: int, total_items: int, subtotal: int }`
- `POST /api/v1/cart/items` (`{ product_id, quantity }`) → upsert/increment item di keranjang (tolak `409` jika `quantity` melebihi stok atau produk tidak aktif/archived), balas `200`/`201` dengan state keranjang terbaru.
- `PUT /api/v1/cart/items/{id}` (`{ quantity }`) → update kuantitas item milik user (anti-IDOR `404`), tolak `409` jika melebihi stok.
- `DELETE /api/v1/cart/items/{id}` → hapus 1 item milik user (anti-IDOR `404`).
- `POST /api/v1/shipping/rates` (`{ address_id, mode: "cart"|"buy_now", cart_item_ids?: int[], product_id?: int, quantity?: int, couriers?: string[] }`) → validasi alamat milik user & `store_settings.origin_subdistrict_id`, hitung `total_weight_grams` & `protective_packaging_fee` (beserta jumlah unit tanaman protektif), panggil gateway RajaOngkir, balas `{ origin_subdistrict_id, destination_subdistrict_id, total_weight_grams, protective_packaging_unit_count, protective_packaging_fee, rates: [{ courier_code, courier_name, service, description, cost, etd }] }`.
- `POST /api/v1/checkout` (`{ mode: "cart"|"buy_now", cart_item_ids?: int[], product_id?: int, quantity?: int, fulfillment_method: "expedition"|"pickup", address_id?: int, courier_code?: string, courier_service?: string, handling_notes?: string }`) → buat pesanan atomik, kurangi stok, hapus `cart_item_ids` jika `mode=cart`, balas `201` dengan `OrderDto` lengkap (`order_code`, `status: "pending_payment"`, `payment_status: "unpaid"`, `expires_at`, breakdown biaya, snapshot alamat, & `items`).

## 3. Rencana Implementasi Bottom-Up (Strict TDD)
1. **Migrasi DB:** `2026-12-07-000011_CreateCartAndOrderTables.php` (`cart_items`, `orders`, `order_items`).
2. **Models & DTOs:** `CartItemModel`, `OrderModel`, `OrderItemModel`, `CartItemDto`, `ShippingRateDto`, `OrderDto`.
3. **Gateway & Services:** `ShippingRateGatewayInterface`, `ShippingRateGatewayException`, `RajaOngkirShippingRateGateway`, `CartService`, `ShippingRateService`, `CheckoutService`.
4. **Validation & Controllers:** `CartValidationRules`, `ShippingRateValidationRules`, `CheckoutValidationRules`, `CartController`, `ShippingController`, `CheckoutController`, `Routes.php`, `Services.php`.
5. **Kontrak OpenAPI:** Tambah seluruh endpoint & schema ke `docs/api/openapi.json` (0 error di `api_linter.py`).
6. **Strict TDD PHPUnit:** `FakeShippingRateGateway`, `RajaOngkirShippingRateGatewayTest`, `CartApiTest`, `ShippingRatesApiTest`, `CheckoutApiTest`.
