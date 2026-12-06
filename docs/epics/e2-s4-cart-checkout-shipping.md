---
epic_name: "E2-S4: Keranjang Parsial & Checkout 1 Layar + API Cek Ongkir"
created_at: "2026-12-07"
status: "COMPLETED"
milestone: "Epik 2 — Dapur Operasional & Mesin Transaksi Inti"
---

# Prasasti Epik E2-S4: Keranjang Parsial & Checkout 1 Layar + API Cek Ongkir

- **Cakupan PRD:** `FR-12`, `FR-13`, `FR-14`, `FR-15`, `RULE-3`, `RULE-4`, `RULE-5`, `RULE-6`, `DEC-3`, `DEC-5`, `DEC-8`, `DEC-14`, `DEC-18`, `DEC-19`, `DEC-22`
- **Prasyarat Terpenuhi:** `E1-S3`, `E2-S2`, `E2-S3`

## Daftar Sub-Tiket
1. - [x] **Fase 1 (`E2-S4a`):** Backend + Migrasi `cart_items`, `orders`, `order_items` + OpenAPI — **Status: Selesai (Issue #24, PR #25)**
2. - [x] **Fase 2 (`E2-S4b`):** Mobile Flutter (Depends: `E2-S4a`) — **Status: Selesai (Issue #26)**
   - Layar Keranjang Belanja (*Checkbox* parsial, stepper `+`/`-`, hapus item, subtotal terpilih, badge App Bar `CartCubit` null-safe), koneksi nyata `+ Keranjang` & `Beli Sekarang`, Checkout 1 Layar Terpadu (*Bottom Sheet* pilih alamat, toggle Ekspedisi vs Ambil di Toko tanpa COD, *Bottom Sheet* pilih kurir RajaOngkir V2, rincian kemasan protektif, & `OrderCreatedPage`).

## Log Perjalanan & Handoff Antar-Fase
- **[2026-12-07] Handoff Fase 1 (`E2-S4a` / Issue #24):** Backend REST API & migrasi `cart_items`, `orders`, `order_items` selesai ter-merge (`13adc68`).
- **[2026-12-07] Handoff Fase 2 (`E2-S4b` / Issue #26):** Mobile Flutter `cart_checkout` lulus `flutter analyze` (0 issues), `226/226` `flutter test` (termasuk Golden `cart_page_loaded.png` & `checkout_page_expedition.png`), `flutter build apk --debug`, serta Adversarial Code Review 3-lensa (fix path `/cart` tanpa double prefix `/api/v1`, sequence guard alamat/kurir, anti-leak `handlingNotes`, & `tabularFigures()`). Epik `E2-S4` tuntas 100% — siap lanjut ke **`E2-S5` (Midtrans Snap Sandbox & Layar Status Pembayaran)**.
