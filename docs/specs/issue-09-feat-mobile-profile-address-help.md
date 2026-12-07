# [TECH SPEC] [FEAT] Issue #9: Mobile Flutter Edit Profil, Buku Alamat + Cascading Picker Wilayah, & Pusat Bantuan FAQ/WhatsApp (E1-S3b)
- **Target GitHub Issue:** [#9](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/9)
- **Branch Terkait:** `feature/issue-9-mobile-profile-address-help`
- **Traceability (`PRD.md`):** `[Covers: FR-5, FR-6, FR-7, RULE-9, RULE-10, RULE-15, DEC-16]`
- **Prasasti Epik:** `docs/epics/e1-s3-profile-address-help.md` (`E1-S3b` — Fase 2 dari 2, *Depends: `E1-S3a` #8*)
- **Arsip Permanen:** `docs/specs/issue-09-feat-mobile-profile-address-help.md`

---

## 1. Gambaran Umum, Analogi, & Alur Sistem
Tiket ini membangun seluruh antarmuka Mobile Flutter (`BLoC/Cubit`, `Dio`, `GoRouter`) untuk melengkapi Epik `E1-S3`: pembaruan biodata profil (`EditProfilePage`), pengelolaan Buku Alamat multi-lokasi (`<= 10` alamat/akun) lengkap dengan pemilih wilayah berjenjang (`Provinsi → Kota → Kecamatan`) dan *handling notes*, serta Pusat Bantuan (FAQ statis + tautan WhatsApp Toko via `url_launcher` + fallback salin nomor).

> **Analogi Sistem:** Bayangkan `EditProfilePage`, `AddressFormPage`, dan `HelpCenterPage` sebagai **meja layanan pelanggan di lobi kios** yang langsung terhubung ke ruang arsip backend (`E1-S3a`): setiap kali pelanggan mengganti biodata, kartu anggota di aplikasi (`AuthSessionCubit`) langsung diperbarui seketika tanpa logout; ketika memilih alamat pengiriman, aplikasi memandu bertahap Provinsi → Kota → Kecamatan agar kurir (`E2-S4`) tidak salah hitung ongkir; dan pintu Pusat Bantuan tetap terbuka bahkan bagi `Guest` yang baru melihat-lihat tanaman.

### Diagram Alur State & Navigasi (`flowchart LR`)

```mermaid
flowchart LR
    AT["Tab Akun (Customer)"] --> EP["Edit Profil (/account/edit-profile)"]
    AT --> AL["Buku Alamat (/account/addresses)"]
    AT --> HC["Pusat Bantuan (/help)"]
    GP["Tab Akun (Guest)"] --> HC
    EP -- "PUT /profile OK" --> SC["AuthSessionCubit.updateAuthenticatedUser"]
    AL -- "+ Tambah / Ubah" --> AF["Form Alamat + Cascading Region Sheet"]
    AF -- "GET /regions/* (+province_id saat Edit)" --> API["Backend REST API (#8)"]
    HC -- "GET /store/help" --> WA["UrlLauncherService (wa.me) / Salin Nomor"]
```

### Sisi Gelap & Biaya Laten (*Trade-Off Disclosure*)
1. **Penambahan Dependensi `url_launcher`:** Menambah footprint biner minimal dan memerlukan konfigurasi `<queries>` (`https`/`whatsapp`) di `AndroidManifest.xml` agar `canLaunchUrl`/`launchUrl` berjalan di Android API 30+. Dimigasi dengan membungkus `url_launcher` di `UrlLauncherService` (*mockable* di unit/widget test) serta tombol fallback **Salin Nomor WhatsApp** (`Clipboard.setData`) bila perangkat/emulator tidak memiliki WhatsApp.
2. **State Sinkronisasi `AuthSessionCubit` Pasca-Edit Profil:** Jika `EditProfilePage` memperbarui nama/telepon di server tetapi tidak menyinkronkan ke `AuthSessionCubit`, `AccountTabView` akan menampilkan data basi. Dimigasi dengan menambahkan `AuthSessionCubit.updateAuthenticatedUser(AuthUser)` yang aman (hanya memancarkan state bila sesi saat ini `AuthSessionAuthenticated`).
3. **Pemisahan `AddressListCubit` vs `AddressFormCubit`:** Menambah jumlah kelas Cubit, namun mencegah hilangnya scroll/daftar alamat saat pengguna membuka form tambah/edit atau membatalkan picker wilayah.

---

## 🎨 Kontrak Antarmuka *(Visual Contract Gate — Pengganti Penpot untuk Eksekusi Otonom)*

### A. Wireframe Kontrak Internal (`402 × 874 px`, Light Mode `DESIGN.md`)
```text
+------------------------------------------+
| <-  Edit Profil                          |  (AppBar, border 1px #E5E5E5)
+------------------------------------------+
| [ Kartu Info Email Read-Only ]           |  #FAFAF8, border #E5E5E5, r=12
|   Email Akun (Tetap): dewi@example.com   |
| Nama Lengkap *                           |  Input r=8, focus 2px #19499F
|   [ Dewi Anggrek                      ]  |
| Nomor Telepon / WhatsApp (Opsional)      |
|   [ 081299990001                      ]  |
|                                          |
| [        Simpan Perubahan        ]       |  #000000, h=48, r=8
+------------------------------------------+

+------------------------------------------+
| <-  Buku Alamat              2 / 10      |  tabularFigures kuota
+------------------------------------------+
| [ Kartu Alamat Utama ]  [Utama] #067647  |  #FFFFFF, border #E5E5E5, r=12
|   Rumah - Dewi Anggrek (081299990001)    |
|   Jl. Anggrek No. 12, Cilacap Selatan... |
|   Catatan: Taruh di teras teduh          |
|   [ Ubah ]   [ Hapus ]                   |
| [ Kartu Alamat Sekunder ]                |
|   Kantor - ...                           |
|   [ Jadikan Utama ] [ Ubah ] [ Hapus ]   |
+------------------------------------------+
| [       + Tambah Alamat Baru       ]     |  Sticky bottom bar, #000000
+------------------------------------------+

+------------------------------------------+
| <-  Pusat Bantuan                        |
+------------------------------------------+
| [ Kartu Kontak WhatsApp Toko ]           |  #F5F8F5 surface-botanical-tint
|   Tunas Mekar Jaya - Cilacap, Jawa Tengah|
|   WhatsApp: 6281200000000 (tabularNums)  |
|   [ Chat WhatsApp Toko ] [ Salin Nomor ] |
| Pertanyaan Umum (FAQ)                    |
|   > Bagaimana pengemasan tanaman hidup?  |  ExpansionTile #FFFFFF
|   > Bagaimana jika memilih Ambil di Toko?|
|   > Berapa lama batas waktu pembayaran?  |
|   > Bagaimana jika tanaman layu/rusak?   |
+------------------------------------------+
```

### B. Kontrak 4 Poin Wajib
1. **Daftar Field Data Sah Tampil:**
   - *Edit Profil:* `email` (*read-only*), `name`, `phone`. (Nol label `role` publik).
   - *Buku Alamat:* jumlah alamat (`X / 10`), `label`, `recipient_name`, `recipient_phone`, `province_name`, `city_name`, `subdistrict_name`, `postal_code`, `full_address`, `handling_notes`, `is_default`.
   - *Pusat Bantuan:* `store_name`, `whatsapp_number`, `whatsapp_url`, `store_address`, serta daftar FAQ statis terkurasi.
2. **Daftar Tombol Aksi & Endpoint Tujuan:**
   - `Simpan Perubahan` (`EditProfilePage`) ➔ `PUT /api/v1/profile`.
   - `Jadikan Utama` (`AddressListPage`) ➔ `PATCH /api/v1/addresses/{id}/default`.
   - `Hapus` + Konfirmasi (`AddressListPage`) ➔ `DELETE /api/v1/addresses/{id}`.
   - `Pilih Provinsi/Kota/Kecamatan` (`AddressFormPage`) ➔ `GET /api/v1/regions/provinces`, `/cities?province_id=`, `/subdistricts?city_id=&province_id=`.
   - `Simpan Alamat` (`AddressFormPage`) ➔ `POST /api/v1/addresses` atau `PUT /api/v1/addresses/{id}`.
   - `Chat WhatsApp Toko` / `Salin Nomor` (`HelpCenterPage`) ➔ `GET /api/v1/store/help` + `UrlLauncherService` / `Clipboard`.
3. **Spesifikasi 5 State Wajib (`DESIGN.md`):**
   - **Default/Populated:** Data kartu datar `1 px #E5E5E5`, `radius 12 px`, font `Inter`/`Roboto`, `tabularFigures` pada kuota `X / 10` & nomor telepon.
   - **Loading:** Indikator/skeleton tenang (`surface-warm-paper`) + **double-submit lock** pada tombol mutasi (`Simpan`, `Jadikan Utama`, `Hapus`).
   - **Empty:** Pada `AddressListPage` saat 0 alamat (`Belum Ada Alamat Tersimpan` + CTA `Tambah Alamat Pertama`) & hasil pencarian picker wilayah kosong.
   - **Error:** Pesan empatik + tombol `Coba Lagi` (pada gagal fetch alamat/wilayah/store help) + fallback `Salin Nomor` jika launcher WhatsApp gagal.
   - **Focus/Disabled:** Focus ring `2 px #19499F` (input), tombol `+ Tambah Alamat` disabled saat `10 / 10`, dan switch `Jadikan Alamat Utama` **disabled** saat mengedit alamat yang sudah utama (`is_default == true`).
4. **Visual Scope Lock:**
   - Dilarang menambah *badge* promosi palsu, emoji dekoratif, foto avatar upload (tidak ada endpoint upload avatar di `E1-S3a`), atau Dark Mode (`ThemeMode.light` terkunci).

### C. Prototype Manifest Penpot (`v2 — Customer App` — Baris 5–6)
- **Nama *Page* Penpot:** `v2 — Customer App` *(dilebur rapi ke alur utama Customer tanpa duplikasi layar hub)*
- **Daftar *Board/Frame* (`402 × 874 px`, *Satu Frame = Satu State*):**
  - `B1-01 — Edit Profil (Default)` *(terhubung dari `08d — Etalase: Akun (Customer)` ➔ `Row — Edit Profil (v2)`)*
  - `B1-02a — Buku Alamat (Daftar Terisi)` & `B1-02b — Buku Alamat (Kosong)` *(terhubung dari `08d` ➔ `Row — Buku Alamat (v2)`)*
  - `B1-03a — Tambah Alamat (Default)` & `B1-03b — Pemilih Wilayah (Bottom Sheet Kecamatan)`
  - `B1-04 — Pusat Bantuan (WhatsApp & FAQ)` *(terhubung dari `08d` ➔ `Row — Pusat Bantuan (v2)`)*
- **Daftar *Play Flow* & Cakupan Wiring:** Terhubung dalam `1. Customer App (Etalase, Auth, Akun)` (Start: `01 — Splash (Loading)`, **28 kabel baru** menyambungkan `08a`–`08d` dan `B1-01`–`B1-05b`, `0 missing`).
- **Rekonsiliasi Konstanta Backend (`🟢 Verified`):** Kuota alamat `X / 10` (`MAX_ADDRESSES_PER_USER = 10`), batas teks `ContactValidators`, & 4 FAQ sesuai `HelpCenterPage`.
- **Pengecualian Non-Kontrak (`[PROTOTYPE-ONLY]`):** Chip `[PROTOTYPE-ONLY] State Kosong` pada `B1-02a` khusus simulasi berpindah ke `B1-02b` di Penpot.
- **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(Seluruh frame diaudit via ekspor PNG Penpot, 0 tabrakan & 0 overflow).*

---

## 2. Peta Berkas Terdampak (*Blast Radius*)

### A. Berkas Eksisting yang Dimodifikasi *(Waspada Regresi)*
1. `mobile/pubspec.yaml` & `mobile/android/app/src/main/AndroidManifest.xml` — Menambah dependensi `url_launcher` dan `<queries>` scheme `https`/`whatsapp`.
2. `mobile/lib/core/error/api_result.dart` — Menambah fungsi helper `guardApiCall<T>()` agar repository baru tidak menduplikasi mapping `DioException`/`FormatException`.
3. `mobile/lib/core/router/app_routes.dart`, `redirect_sanitizer.dart`, & `app_router.dart` — Menambah rute `/help` (Guest & Customer), `/account/edit-profile`, `/account/addresses`, `/account/addresses/new`, `/account/addresses/:id/edit` (Customer-only) beserta guard dinamis `_isCustomerProtectedPath()`, validasi `:id` positif, dan whitelist `sanitizeCustomerRedirect()` (`Opsi A`).
4. `mobile/lib/core/network/auth_interceptor.dart` — Menambahkan `'/store/help'` ke `_publicPaths` agar tidak memicu refresh/melampirkan Bearer saat Guest offline/bootstrapping.
5. `mobile/lib/app.dart` — Menyediakan parameter opsional (`nullable`) untuk `ProfileRepository`, `AddressRepository`, `HelpRepository`, dan `UrlLauncherService` beserta fallback dari `DioClient` bersama agar 100% kompatibel dengan widget test eksisting.
6. `mobile/lib/features/auth/presentation/cubit/auth_session_cubit.dart` — Menambah `updateAuthenticatedUser(AuthUser user)`.
7. `mobile/lib/features/shell/presentation/widgets/account_tab_view.dart` & `customer_shell_page.dart` — Mengaktifkan menu `Edit Profil`, `Buku Alamat`, `Pusat Bantuan` untuk `Customer`, serta tombol `Pusat Bantuan` untuk `Guest`.

### B. Berkas Baru yang Dibuat
1. **Profile Feature (`mobile/lib/features/profile/`):**
   - `domain/profile_repository.dart`
   - `data/profile_remote_datasource.dart`, `data/profile_repository_impl.dart`
   - `presentation/cubit/edit_profile_cubit.dart`, `edit_profile_state.dart`
   - `presentation/pages/edit_profile_page.dart`
2. **Addresses Feature (`mobile/lib/features/addresses/`):**
   - `domain/region_item.dart`, `domain/user_address.dart`, `domain/address_upsert_input.dart`, `domain/address_repository.dart`
   - `data/region_item_model.dart`, `data/user_address_model.dart`, `data/address_remote_datasource.dart`, `data/address_repository_impl.dart`
   - `presentation/cubit/address_list_cubit.dart`, `address_list_state.dart`, `address_form_cubit.dart`, `address_form_state.dart`
   - `presentation/pages/address_list_page.dart`, `address_form_page.dart`
   - `presentation/widgets/address_card.dart`, `region_picker_sheet.dart`
3. **Help Feature (`mobile/lib/features/help/`):**
   - `domain/store_help_info.dart`, `domain/help_repository.dart`, `domain/url_launcher_service.dart`
   - `data/store_help_model.dart`, `data/help_remote_datasource.dart`, `data/help_repository_impl.dart`, `data/platform_url_launcher_service.dart`
   - `presentation/cubit/help_cubit.dart`, `help_state.dart`
   - `presentation/pages/help_center_page.dart`
4. **Tests & Fixtures (`mobile/test/`):**
   - `test/fixtures/profile_address_help_fixtures.dart`
   - `test/unit/profile_address_help_models_test.dart`, `test/unit/profile_address_help_repositories_test.dart`
   - `test/bloc/edit_profile_cubit_test.dart`, `test/bloc/address_list_cubit_test.dart`, `test/bloc/address_form_cubit_test.dart`, `test/bloc/help_cubit_test.dart`
   - `test/widget/profile_address_help_pages_test.dart`
   - `test/golden/profile_address_help_golden_test.dart` (+ PNG goldens `402 × 874 px`)

---

## 3. Rencana Implementasi *Bottom-Up*

1. **Lapisan 0 — Dependensi & Core Guard:**
   - Tambah `url_launcher` di `mobile/pubspec.yaml`, konfigurasi `<queries>` (`https`/`whatsapp`) di `AndroidManifest.xml`, serta tambah `guardApiCall<T>()` di `api_result.dart` (menangani `DioException`, `FormatException`, & fallback exception tak terduga).
   - Tambahkan `'/store/help'` ke `AuthInterceptor._publicPaths` (dan `Options(extra: {'skipAuth': true})` pada `HelpRemoteDataSource`).
   - Perbarui `AppRouter` dengan `_isCustomerProtectedPath()` (menutup celah rute dinamis `:id`), validasi `:id` integer positif (`<= 0`/non-int diarahkan ke `_NotFoundPage`), dan perluas `sanitizeCustomerRedirect()` untuk `/help` serta sub-rute `/account/*` tervalidasi.
2. **Lapisan 5 — Domain, DTO Models, RemoteDataSource, Repository, & Cubits:**
   - `UserAddressModel`, `RegionItemModel`, & `StoreHelpModel` mem-parsing JSON persis sesuai `docs/api/openapi.json` (#8), menangani nullable fields secara aman.
   - `ProfileRemoteDataSource::updateProfile`: wajib mengirim key `'phone': null` secara eksplisit bila kosong agar nomor lama terhapus di server.
   - `AddressRepository::getAddressById(int id)`: mendukung *fast-path* `state.extra` **dan** fallback `GET /api/v1/addresses/{id}` bila `state.extra == null` (deep-link / web refresh) + deteksi `404 NOT_FOUND` via `ServerFailure(statusCode: 404)`.
   - `EditProfileCubit`: validasi paritas regex backend (`^(?=(?:\D*\d){8,})\+?[0-9\s\-()]{8,20}$`), `PUT /api/v1/profile`, & sinkronisasi ke `AuthSessionCubit.updateAuthenticatedUser()`.
   - `AddressListCubit`: `loadAddresses()`, `setDefaultAddress(id)`, `deleteAddress(id)` dengan tracking `mutatingAddressId` (double-submit lock) serta **reload daftar** setelah `deleteAddress` sukses (karena auto-promote backend).
   - `AddressFormCubit`: monotonic sequence counter (`_citiesSeq`, `_subdistrictsSeq`) untuk mencegah *stale callback overwrite*, reset anak otomatis saat induk berubah, *cold-cache self-healing* (`provinceId` pada `getSubdistricts`), lock switch `isDefault` saat `editingAddress?.isDefault == true`, serta mapping `ValidationFailure.fieldErrors` untuk `province_id`, `city_id`, `subdistrict_id`, `is_default`, dan `addresses`.
   - `HelpCubit` & `PlatformUrlLauncherService`: `loadStoreHelp()` terisolasi pada kartu WhatsApp (FAQ statis tetap tampil meski offline/503), validasi URL hanya `https` ke `wa.me` / `api.whatsapp.com`, tangkap `PlatformException` bersih + fallback salin nomor.
3. **Lapisan 6 — UI Modular (`< 250` baris/file) & Integrasi `GoRouter`:**
   - Pecah `AddressFormPage` & `RegionSelectorSection` agar tiap widget `< 250` baris; `RegionPickerBottomSheet` wajib `StatefulWidget` dengan `dispose()` bersih & error/retry state; `AddressCard` & `HelpCenterPage` wajib tap target `>= 44×44 px` dan `AppTypography.tabularMeta` (`tabularFigures`).
   - Wiring `EditProfilePage`, `AddressListPage`, `AddressFormPage`, `HelpCenterPage` di `AccountTabView`, `CustomerShellPage` (pintu `Pusat Bantuan` untuk `Guest`), & `AppRouter`.

---

## 4. Rencana Verifikasi & *Strict TDD* (Jaring Pengaman)
1. **Fase Red (Sebelum Kode Produksi Baru):** Tulis unit, `bloc_test`, dan widget test lengkap untuk DTO parsing, repository mapping, state transition Cubits, lock switch alamat utama, kuota 10 alamat, akses `Guest` ke `/help` + fallback salin nomor, dan guard `GoRouter`.
2. **Fase Green & Refactor:** Implementasikan lapisan 0, 5, dan 6 *Bottom-Up*.
3. **Four-Tier Verification:**
   - `flutter analyze` (`0` errors, `0` warnings).
   - `flutter test` (seluruh test lama + baru + Golden Tests `402 × 874 px` 100% pass).
   - `flutter build apk --debug` atau compile sanity sukses Exit Code 0.
