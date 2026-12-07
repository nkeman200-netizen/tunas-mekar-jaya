# [TECH SPEC] [CHORE] Issue #59: Uji End-to-End UJ-1..UJ-5, Hardening Rilis, & `/ship` v1.0.0 (`E3-S5`)
- **Target GitHub Issue:** #59 (`E3-S5`)
- **Branch Terkait:** `chore/issue-59-release-hardening-ship`
- **Traceability (`PRD.md`):** `[Covers: FR-1..FR-28, RULE-1..RULE-15, UJ-1..UJ-5]`
- **Arsip Permanen:** `docs/specs/issue-59-chore-release-hardening-ship.md`

---

## 1. Sasaran NFR & Lingkup Rilis (`/ship` v1.0.0)
1. **Verifikasi *End-to-End* Lintas Modul (`UJ-1`–`UJ-5`):**
   - Menulis `backend/tests/feature/EndToEndJourneysApiTest.php` yang mensimulasikan alur riil berkesinambungan dari awal sampai akhir tanpa mengisolasi satu controller saja:
     - `Owner` mengatur `store-settings` (origin + tarif kemasan protektif), membuat akun `Staff`, & menerbitkan voucher `PANEN20K` + `LIMIT1` (`UJ-5`).
     - Verifikasi isolasi RBAC (`RULE-11`): akun `Staff` yang login ditolak `403` pada 6 endpoint eksklusif `Owner` (`store-settings`, `staff`, `owner/vouchers`, `owner/cancellations`, `owner/reviews/{id}/visibility`, `owner/reports/sales`).
     - `Staff` membuat kategori, produk tanaman protektif (`butuh_kemasan_protektif = 1`), produk pelengkap non-protektif (`pot`), & produk lama yang akan diarsipkan (`UJ-4`, `RULE-12`).
     - `Customer` registrasi/login serta menguji alur Auth OTP (`POST /api/v1/auth/forgot-password` -> `reset-password` -> token lama `401` -> login ulang dengan sandi baru).
     - `Customer` menambah alamat, mendaftarkan token FCM, menambah ke keranjang, memvalidasi voucher + checkout ekspedisi, meminta token Midtrans Snap, menguji penolakan signature invalid (`401`) & skenario **Pembayaran Gagal -> Ubah Metode** (`deny` -> re-issue `-R2`), memicu HTTP Webhook SHA-512 `settlement` + replay idempotency 2x (`200 OK` tanpa mutasi ganda), memantau notifikasi inbox, menerima resi dari `Staff`, menekan `Pesanan Diterima`, lalu mengirim ulasan yang muncul di rating katalog & dapat dimoderasi `Owner` (`UJ-1`, `UJ-4`, `UJ-5`).
     - `Staff` mengarsipkan produk lama (`DELETE /api/v1/admin/products/{id}`): hilang dari etalase publik, utuh pada riwayat `order_items`, dan aman dilewati ke `skipped_items` pada `POST /api/v1/orders/{id}/buy-again` (`UJ-4`).
     - `Customer` ke-2 melakukan `Beli Sekarang` metode **Ambil di Toko** (`Rp0` ongkir & kemasan), melunasi via Webhook, memverifikasi `Siap Diambil` & `Selesai` (`UJ-2`).
     - `Customer` ke-2 menguji penuh skenario `UJ-3` & `RULE-6`/`RULE-7`: (a) batal instan saat `pending_payment` dengan memulihkan stok + kuota `LIMIT1`, (b) `Auto-Cancel` pesanan melewati `expires_at` 1 jam + pemulihan stok, serta (c) checkout ulang memakai kuota `LIMIT1` (membuktikan `used_count` kembali `0`), melunasi via Webhook, mengajukan pembatalan ber-alasan (`cancel_requested`) -> `Owner` menyetujui & memulihkan stok + kuota voucher `LIMIT1` (dibuktikan valid kembali untuk checkout baru) -> menandai `Refund Selesai` -> memverifikasi KPI **Laporan Ringkas Penjualan `Owner`** menghitung omzet bersih (`448.000`), omzet kotor (`583.000`), dan refund selesai (`135.000`) secara presisi (`UJ-3`, `UJ-5`).
2. **Pre-Flight Security, Utang Teknis Sadar (`ADR-2026-12-07-G`), & Hardening Check:**
   - Memastikan nol file `.env` / secret ter-track Git, `.gitignore` aktif, `backend/.env.example` lengkap, working tree bebas file sementara, dan `AppConfig.apiBaseUrl` menolak HTTP polos pada `kReleaseMode`.
   - Mendokumentasikan jujur utang teknis sadar `ADR-2026-12-07-G` (Mobile Android masih menggunakan `NoopPushTokenProvider` + Inbox Notification polling hingga proyek Firebase/`google-services.json` ditautkan) dan catatan signing keystore debug/release di `CHANGELOG.md` & `DEMO_UAS_CHEAT_SHEET.md`.
3. **Artefak Rilis `v1.0.0`:**
   - Menerbitkan `CHANGELOG.md` SemVer `v1.0.0` (`2026-12-07`) merangkum seluruh Epik 0–3.
   - Menerbitkan `docs/release/DEMO_UAS_CHEAT_SHEET.md` berisi *Elevator Pitch*, urutan demo 3 menit `UJ-1`–`UJ-5`, & panduan build/deploy produksi (termasuk `CI_ENVIRONMENT=production`, `app.forceGlobalSecureRequests=true`, `MAIL_DRIVER=smtp`, `FCM_DRIVER=firebase`, cron `orders:auto-cancel`, dan `--dart-define=API_BASE_URL=https://...`).

---

## 2. Verifikasi Final Gate
- `php vendor/phpunit/phpunit/phpunit` penuh lolos 100%.
- `flutter analyze` (`0 issues`), `flutter test` penuh lolos 100%, `flutter build apk --debug --android-skip-build-dependency-validation` & `flutter build apk --release --dart-define=API_BASE_URL=https://api.tunasmekar.example/api/v1 --android-skip-build-dependency-validation` Exit Code `0`.
- `api_linter.py` (`0 Errors`) & `breaking_change_detector.py` vs baseline `git show main:docs/api/openapi.json` (`0 Breaking Changes`).
- Adversarial Code Review `CLEAN`.
