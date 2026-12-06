---
epic_name: "E2-S4: Keranjang Parsial & Checkout 1 Layar + API Cek Ongkir"
created_at: "2026-12-07"
status: "IN_PROGRESS"
milestone: "Epik 2 — Dapur Operasional & Mesin Transaksi Inti"
---

# Prasasti Epik E2-S4: Keranjang Parsial & Checkout 1 Layar + API Cek Ongkir

- **Cakupan PRD:** `FR-12`, `FR-13`, `FR-14`, `FR-15`, `RULE-3`, `RULE-4`, `RULE-5`, `RULE-6`, `DEC-3`, `DEC-5`, `DEC-8`, `DEC-14`, `DEC-18`, `DEC-19`, `DEC-22`
- **Prasyarat Terpenuhi:** `E1-S3`, `E2-S2`, `E2-S3`

## Daftar Sub-Tiket
1. - [x] **Fase 1 (`E2-S4a`):** Backend + Migrasi `cart_items`, `orders`, `order_items` + OpenAPI — **Status: Selesai (Issue #24)**
   - REST API Keranjang Belanja (`GET /api/v1/cart`, `POST /api/v1/cart/items`, `PUT /api/v1/cart/items/{id}`, `DELETE /api/v1/cart/items/{id}`)
   - REST API Cek Ongkir RajaOngkir Komerce V2 tingkat Kecamatan (`POST /api/v1/shipping/rates`) + Biaya Kemasan Protektif per item tanaman (`butuh_kemasan_protektif = true`)
   - REST API Checkout 1 Layar (`POST /api/v1/checkout`) mendukung `cart` (parsial) & `buy_now`, logistik `expedition` vs `pickup` (tanpa COD), serta penguncian stok atomik (`ORDER BY id ASC FOR UPDATE`) + `expires_at = +1 jam`.
2. - [ ] **Fase 2 (`E2-S4b`):** Mobile Flutter (Depends: `E2-S4a`) — **Status: Backlog**
   - Layar Keranjang Belanja (*Checkbox* parsial, stepper `+`/`-`, hapus item, subtotal terpilih, badge App Bar), koneksi `+ Keranjang` & `Beli Sekarang` di Detail Produk, serta Checkout 1 Layar Terpadu (*Bottom Sheet* pilih alamat, toggle Ekspedisi vs Ambil di Toko, *Bottom Sheet* pilih kurir real-time, rincian kemasan protektif, & Buat Pesanan).

## Log Perjalanan & Handoff Antar-Fase
- **[2026-12-07] Handoff Fase 1 (`E2-S4a` / Issue #24):** Backend Keranjang, Cek Ongkir RajaOngkir V2 (`ShippingRateGatewayInterface`), dan Checkout 1 Layar + skema future-proof `orders`/`order_items` selesai lulus 106 PHPUnit & Adversarial Review (perbaikan TOCTOU `cart_items`, `addItem` lock, validasi array/quantity, & `ENGINE=InnoDB`). Catatan untuk `E2-S4b`: seluruh endpoint `cart`, `shipping/rates`, dan `checkout` aktif di `docs/api/openapi.json` memakai `snake_case`.
