---
trigger: model_decision
description: "Load whenever designing UI layouts, styling CSS/Tailwind/Flutter themes, selecting color tokens, typography, spacing, running /prototype, auditing visual UI quality, or recording Design Decision Records (DDR) for Tunas Mekar Jaya."
---
<!-- forge_meta: version="3.2.0" forged_at="2026-12-01" project="Tunas Mekar Jaya" updated_at="2026-12-03" -->
# DESIGN CONSTITUTION: Tunas Mekar Jaya

> 🎨 **KONSTITUSI VISUAL TUNGGAL PROYEK (KHUSUS FRONTEND / FULLSTACK)**
> Dokumen ini adalah kembaran `.agents/rules/ARCHITECTURE.md` khusus ranah visual & interaksi. Seluruh perancangan di `/prototype`, penulisan komponen di `/execute`, dan verifikasi di `/review` **WAJIB** tunduk pada 7 pilar di dokumen ini agar seluruh halaman aplikasi memiliki satu jiwa visual yang utuh (*Zero Frankenstein UI & Zero AI Slop*).

---

## 1. Creative North Star & Brand Tone
- **Arah Rasa & Karakter Visual Awal:** **Clean Botanical Modern — *Strict Zero AI-Slop***: **80% minimalis bersih & tegas modern** yang setia pada logo resmi **Tunas Mekar Jaya** dan Design System `LaporanUTS_Kelompok5_Revisi.docx` Bab 3.7 (*Light Mode* fokus, latar `#FFFFFF`, Primary `#000000`, Secondary `#19499F`, Text `#20242A`/`#666666`, Success `#067647`, Error `#B42318`, tipografi Roboto/Inter, 8-Point Grid, margin `16 px`, frame acuan `402 × 874 px`), diperkaya **20% sentuhan hangat botani fungsional** (*surface tint* lembut `#F5F8F5`/`#FAFAF8`, ruang napas lebar bagi fotografi tanaman asli, aksen hijau botani khusus informasi biologis & status nyata, serta *microcopy* yang manusiawi). **HARAM** menambahkan *badge* promosi palsu, emoji dekoratif, atau keterangan kaki yang tidak memiliki fungsi transaksi maupun informasi biologis nyata (`PRD.md` `RULE-15`).

## 2. Named Design Rules (Hukum Visual Bernama)
1. **The Zero AI-Slop & Functional-Only Rule:** Setiap elemen visual wajib membawa fungsi transaksi atau informasi biologis nyata (ukuran pot, media tanam, kondisi daun, stok, status pesanan). **DILARANG KERAS** menambahkan *badge* hiasan (*"✨ Fresh Pick"*, *"🌿 Eco"*), emoji dekoratif, atau *footnote* basa-basi.
2. **The Gallery Canvas Rule (80/20 Botanical Restraint):** 80% ruang layar dipertahankan putih bersih (`#FFFFFF`) agar foto tanaman hias menjadi fokus utama. Aksen hijau botani (`#067647`) khusus konfirmasi sukses & info biologis fungsional, biru (`#19499F`) khusus tautan interaktif & kredibilitas transaksi.
3. **The Contrast Floor & Thumb-Zone Rule:** Seluruh teks fungsional wajib memenuhi kontras **WCAG 2.1 Level AA** ($\ge 4.5:1$ normal, $\ge 3:1$ besar), dan seluruh target sentuh utama wajib minimum **`44 × 44 px`** (ideal `44–48 px`) dengan margin luar `16 px`.
4. **The Tabular Commerce Data Rule:** Seluruh angka harga (`Rp`), subtotal, ongkir RajaOngkir, biaya kemasan protektif, diskon voucher, *countdown timer* 1 jam, dan stok wajib mengaktifkan **`FontFeature.tabularFigures()`** (*tabular-nums*).

## 3. Color Tokens & Peran Semantik
Seluruh warna **WAJIB** diakses melalui token tema (`AppColors` di Flutter & CSS variables di Penpot/Web)—**DILARANG** hardcode `Color(0xFF...)` di widget:

| Token Semantik | Nilai HEX | Peran Visual & Batas Pemakaian |
| :--- | :---: | :--- |
| `canvas-bg` | `#FFFFFF` | Latar kanvas utama (*Light Mode* terkunci; *Dark Mode* ditunda ke v2). |
| `surface-card` | `#FFFFFF` | Permukaan kartu produk, pesanan, & checkout (dipisahkan `border-subtle`). |
| `surface-botanical-tint` | `#F5F8F5` | Permukaan botani lembut khusus *Tips Perawatan Awal* & info biologis. |
| `surface-warm-paper` | `#FAFAF8` | Pengisi ringan (*input fill*, kotak ringkasan biaya, *skeleton base*). |
| `border-subtle` | `#E5E5E5` | Garis tepi `1 px` kartu, *divider*, & batas default input. |
| `ink-primary` | `#20242A` | Teks utama (judul layar, nama produk, harga, spesifikasi fisik). |
| `ink-secondary` | `#666666` | Teks sekunder (label bantuan, *placeholder*, metadata kurir/tanggal). |
| `brand-primary` | `#000000` | Penegas CTA utama (*Masuk*, *Beli Sekarang*, *Checkout*, *Bayar*). |
| `brand-secondary` | `#19499F` | Aksen biru kredibilitas: tautan (*Ubah Alamat/Kurir*), *focus ring*, tab aktif. |
| `state-success` | `#067647` | Hijau botani semantik: *Pembayaran Berhasil*, *Selesai*, stok tersedia, info biologis. |
| `state-warning` | `#B54708` | Peringatan: *Menunggu Pembayaran* (*countdown* 1 jam), stok menipis, *Menunggu Refund*. |
| `state-danger` | `#B42318` | Kesalahan: validasi gagal, *Pembayaran Gagal*, *Dibatalkan*, aksi arsip. |

## 4. Typography Hierarchy & Scale
Pasangan font UTS: **Inter** (Heading, judul kartu, tombol, angka `tabularFigures`) & **Roboto** (Body, spesifikasi biologis, form, caption). Lantai ukuran minimum fungsional **`12 px`**:

| Peran Tipografi | Keluarga Font | Ukuran & Bobot | `line-height` | `letter-spacing` |
| :--- | :--- | :--- | :---: | :---: |
| **Page Heading** | Inter / Roboto | `20 px` — SemiBold `600` / Medium `500` | `24 px` (`1.20`) | `-0.2 px` |
| **Section Header** | Inter / Roboto | `18 px` — Medium `500` | `24 px` (`1.33`) | `-0.1 px` |
| **Card / Sub-Section Title** | Inter | `15–16 px` — SemiBold `600` | `22 px` (`1.38`) | `0 px` |
| **Primary CTA Button** | Inter / Roboto | `16 px` — Medium `500` / SemiBold `600` | `22 px` (`1.38`) | `0.1 px` |
| **Body & Form Label** | Roboto | `14 px` — Regular `400` *(Label `500`)* | `20 px` (`1.43`) | `0 px` |
| **Caption & Helper Text** | Roboto | `12 px` — Regular `400` | `16.8 px` (`1.40`) | `0.1 px` |
| **Numeric Price & Timer** | Inter (`tabularFigures`) | `14–20 px` — SemiBold `600` / Bold `700` | `1.25` | `0 px` |

## 5. Elevation, Depth, & Shapes (Disiplin Border-Radius)
- **Grid & Spasi:** Frame acuan **`402 × 874 px`**, **8-Point Grid** (`4, 8, 12, 16, 24, 32 px`), margin luar `16 px`, grid katalog 2 kolom (*gutter* `12–16 px`), jarak input `14–16 px`.
- **Flat-First Discipline:** Kartu produk, keranjang, pesanan, & checkout datar (*flat*) dengan border `1 px #E5E5E5`. Elevasi tipis (`blur: 8 px`, `y: -2 px`, `rgba(0,0,0,0.05)`) hanya pada *Bottom Navigation Bar*, *Sticky CTA Bar*, & *Bottom Sheet* / *Modal*.
- **Border-Radius Spesifik:** Status label fungsional `6 px` (chip filter `999 px`), Form Input & Button CTA `8 px`, Kartu Produk/Pesanan/Tips `12 px`, *Bottom Sheet* & *Modal Dialog* `16 px`.

## 6. Component Anatomy & 5 Mandatory States
- **Primary Button:** `#000000` / teks `#FFFFFF`, tinggi `44–48 px`, radius `8 px`.
- **Secondary / Outlined Button:** `#FFFFFF` / border `1.5 px #000000` (atau `#19499F`), tinggi `44–48 px`, radius `8 px`.
- **Form Input:** Tinggi sentuh `44 px`, radius `8 px`, *focus ring* `2 px #19499F` (atau `#B42318` saat invalid + pesan error 1 baris).
- **Navigasi Etalase (`DEC-10`):** *Bottom Navigation Bar* `64–72 px` berisi **4 Tab** (`Beranda`, `Favorit`, `Pesanan`, `Akun`) + ikon **Keranjang** (ber-badge angka) & **Notifikasi** di *App Bar*.
- **5 Status Permukaan Wajib:** (1) **Default/Populated**, (2) **Loading** (*Skeleton/Shimmer* + *double-submit lock* pada tombol mutasi), (3) **Empty** (ikon garis tipis + 1 kalimat + 1 tombol terarah), (4) **Error** (pesan empatik + *Coba Lagi* / *Ubah Metode*), (5) **Focus/Disabled** (`2 px #19499F` & status nonaktif visual eksplisit).

## 7. Do's & Don'ts + Lokasi Fisik Token
- **Do's:** (1) Jadikan fotografi tanaman berasio `1:1` / `4:3` pusat perhatian di kanvas putih; (2) Tampilkan spesifikasi biologis nyata terstruktur; (3) Jaga 6 optimasi UX marketplace `PRD.md`; (4) Gunakan *microcopy* status jelas & menenangkan.
- **Don'ts:** (1) Haram *badge* dekoratif/promosi palsu, emoji hiasan, atau *footnote* tak berfungsi; (2) Haram palet neon/gradasi mencolok/`rounded-3xl shadow-2xl` seragam; (3) Haram `Color(0xFF...)` *hardcoded* di widget; (4) Haram elemen di luar `PRD.md` (COD, pilih metode ganda sebelum Snap, hapus permanen).
- **Single Source of Truth Token:** Produksi Flutter di `mobile/lib/core/theme/` (`app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_theme.dart` terkunci `ThemeMode.light`); pratinjau Penpot/Web di `docs/design/design-tokens.css`.

---

## 8. Protokol Perubahan Desain (Design Decision Records / DDR)
Dokumen ini dikalibrasi tuntas pada **Epik 0 (Pra-Sprint Bootstrap)**. Jika di tengah pengembangan tim menyepakati perubahan besar pada palet warna, pasangan font, atau anatomi komponen inti, AI dan UI Lead **WAJIB** mencatatnya sebagai entri DDR di bawah ini (dilarang mengubah gaya visual secara sepihak di satu halaman saja!):

```markdown
### [DDR-YYYY-MM-DD]: <Judul Perubahan Visual>
- **Status:** [Disahkan / Digantikan]
- **Alasan Perubahan:** <Mengapa penyesuaian visual ini dibutuhkan?>
- **Keputusan Token / Aturan Baru:** <Rincian perubahan palet/font/radius>
- **Komponen Terdampak:** <Daftar berkas/halaman yang diselaraskan>
```

<!-- DDR_LOG_START -->
<!-- Catatan: Entri DDR baru ditambahkan tepat di bawah baris ini dan dilindungi otomatis saat /forge-update. -->
<!-- DDR_LOG_END -->
