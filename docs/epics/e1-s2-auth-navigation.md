---
epic_name: "e1-s2-auth-navigation"
created_at: "2026-12-03"
status: "IN_PROGRESS"
milestone: "Epik 1: Fondasi Aplikasi & MVP Inti"
---

# EPIK: E1-S2 — Autentikasi JWT, RBAC, & Navigasi Adaptif

> **Induk Roadmap:** [ROADMAP.md](../../ROADMAP.md) — Epik 1 (`E1-S2`, *Depends: `E1-S1`*)  
> **Cakupan PRD:** `FR-1`, `FR-2`, `FR-3`, `FR-4`, `RULE-10`, `RULE-11`, `DEC-6`, `DEC-9`, `DEC-10` ([PRD.md](../../PRD.md))  
> **Keputusan Arsitektur Terkait:** `[ADR-2026-12-03]` di [.agents/rules/ARCHITECTURE.md](../../.agents/rules/ARCHITECTURE.md)

## 1. Latar Belakang & Nilai Bisnis
Sub-poin `E1-S2` membangun gerbang identitas, otorisasi peran (`Guest`, `Customer`, `Staff`, `Owner`), dan pemisahan navigasi adaptif (Etalase 4 Tab vs Mode Admin Flutter) pada aplikasi **Tunas Mekar Jaya**.

Karena `E1-S2` menyentuh dua wilayah kritis lintas monorepo (`backend/` CodeIgniter 4 dan `mobile/` Flutter) dengan *blast radius* 30–40 berkas jika digabung dalam 1 PR tunggal, pengerjaan dipecah menjadi **2 fase atomik berurutan** (*Contract-First Modular Delivery*) untuk menjaga kedisiplinan *Strict TDD*, memudahkan *Hard-Block* `/review`, dan mempercepat jalur kerja paralel tim 3 orang setelah `docs/api/openapi.json` & `AuthFilter`/`RoleFilter` stabil di `main`.

## 2. Konsensus Arsitektur & Invariant Inti
1. **Kontrak Tunggal FE ↔ BE (`Contract-First`):** Fase 1 (`E1-S2a`) wajib mengunci seluruh 8 endpoint `/api/v1/auth/*` dan skema error (`401`, `403`, `422`, `429`) di `docs/api/openapi.json` sebelum Fase 2 (`E1-S2b`) dimulai.
2. **Pasangan *Strict Reuse Detection* ↔ *Single-Flight Refresh Lock*:** Karena Fase 1 (`E1-S2a`) menerapkan *Strict Reuse Detection* (`revoked_at IS NOT NULL` ➔ cabut seluruh `refresh_tokens` aktif milik `user_id` dalam DB Transaction + `SELECT ... FOR UPDATE`), interceptor `Dio` di Fase 2 (`E1-S2b`) **WAJIB** mengimplementasikan *single-flight refresh queue/lock* agar permintaan paralel saat Access Token (15 menit) kedaluwarsa tidak memicu *false-positive logout*.
3. **Jadwal Aktivasi SMTP Sandbox (`OtpMailerInterface` — Anti-Lupa Utang Teknis):**
   - Selama Fase 1 (`E1-S2a`, unit/feature test PHPUnit & uji lokal): diizinkan menggunakan `MAIL_DRIVER=log` pada environment `development`/`testing` (*fail-closed* di `production`; OTP dilarang keras masuk respons JSON API).
   - Saat **Fase 2 (`E1-S2b`, uji *end-to-end* layar *Lupa Kata Sandi* di Flutter)** dan batas akhir **`E3-S5` (`/ship`)**: tim **WAJIB** mengaktifkan kredensial SMTP Sandbox aktif (mis. *Mailtrap Sandbox*) di `backend/.env` lokal dengan `MAIL_DRIVER=smtp` dan memverifikasi email OTP sungguhan diterima di kotak masuk.

## 3. Master Checklist Pelaksanaan
- [x] **Fase 1 (`E1-S2a`):** Backend Autentikasi JWT, Rotasi *Refresh Token*, Lupa Sandi OTP, RBAC Filters, & Kontrak OpenAPI (Target Modul: `backend/app/Filters/`, `backend/app/Services/`, `backend/app/Controllers/Api/V1/`, `docs/api/openapi.json`) — Status: Done / Ready for PR (Issue [#3](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/3)) — *Depends: `E1-S1` (#1)*
- [ ] **Fase 2 (`E1-S2b`):** Mobile Auth Flow (Splash, Login/Register/Lupa/Ubah Sandi), *Secure Storage*, Dio *Single-Flight Auto-Refresh*, & Shell Navigasi 4 Tab vs Mode Admin (Target Modul: `mobile/lib/core/network/`, `mobile/lib/core/router/`, `mobile/lib/features/auth/`, Penpot `/prototype`) — Status: In Progress — Sub-PR 2.1 Ready for PR / Sub-PR 2.2 Planned (Issue [#5](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/5), dikirim dalam 2 Sub-PR berurutan sesuai keputusan `B2`) — *Depends: `E1-S2a` (#3)*
  - [x] **Sub-PR 2.1 (`E1-S2b-1`):** Core Auth Engine (`TokenStorage` + `android:allowBackup="false"`, `AuthInterceptor` *single-flight* + `sessionEpoch`, `AppTheme.light`, `AuthRepositoryImpl` `A2`, Cubits, & 6 Layar Auth + TDD Tests) — `Part of #5`
  - [ ] **Sub-PR 2.2 (`E1-S2b-2`):** `GoRouter` Guard (`2A`), Shell 4 Tab Etalase (`GuestPromptView`), Mode Admin (`Staff` 4 modul vs `Owner` 9 modul), *Flutter Golden Tests*, & Verifikasi E2E Mailtrap — `Closes #5`

## 4. Log Perjalanan & Keputusan Penting
- **2026-12-03:** Pemecahan `E1-S2` menjadi 2 fase atomik (`E1-S2a` Backend/OpenAPI + `E1-S2b` Mobile Flutter) disahkan pada `/feature-spec`; Issue [#3](https://github.com/nkeman200-netizen/tunas-mekar-jaya/issues/3) diterbitkan untuk Fase 1; `[ADR-2026-12-03]` dicatat di `.agents/rules/ARCHITECTURE.md` untuk `OtpMailerInterface` dan *Strict Reuse Detection*.
- **2026-12-04:** Prasasti epik diselaraskan mengikuti skema resmi `project-epic-persistence` dan ditautkan langsung ke sub-bullet `E1-S2a`/`E1-S2b` di `ROADMAP.md` untuk mencegah `/review #3` mencentang `E1-S2` induk sebelum Fase 2 tuntas.
- **2026-12-04 (Kontrak `E1-S2a` ➔ `E1-S2b`):** Disahkan bahwa `PUT /api/v1/auth/password` (`4A`) mengembalikan pasangan `{ access_token, refresh_token, token_type, expires_in }` baru sembari mencabut 100% refresh token lama dan menaikkan `users.token_version` (`B2`, sehingga Access Token lama langsung ditolak `401 TOKEN_INVALID`). Pada `E1-S2b`, Flutter wajib langsung menimpa token tersimpan di `flutter_secure_storage` setelah ubah sandi sukses, serta membaca `UserProfile` (`id`, `name`, `email`, `phone`, `role`, `is_active: bool`, `created_at: ISO-8601`).
- **2026-12-04 (Audit `/review` #3 Lulus):** Seluruh 57 tes PHPUnit (587 *assertions*), `php -l` (0 error), `api_linter.py` (96.3/100, 0 error), dan `breaking_change_detector.py` (0 breaking vs `origin/main`) lulus. Hardening tambahan dari Adversarial Review 3-Lensa selesai diterapkan: anti-bypass `phone: []`/`false`, Argon2id hashing pasca-verifikasi OTP, urutan lock kanonik anti-deadlock `users -> password_reset_tokens -> refresh_tokens`, `A2` (`PasswordResetTokenModel` dipakai di fixture & tes), `B2` (naikkan `token_version` seketika saat `REFRESH_TOKEN_REUSED`), serta `C1` (`ratelimit:10,60,auth_password` pada `PUT /auth/password`; *accepted risk*: `FileHandler` cache lokal non-atomik untuk skala UAS, migrasi Redis saat produksi).
- **2026-12-04 (Tech Spec Issue #5 `E1-S2b` Final):** Lulus Adversarial Plan Review 3-Lensa dengan seluruh 8 tambalan `[DETERMINISTIC]` (`sessionEpoch`, `shouldAttachAuth`, `AndroidManifest.xml allowBackup="false"`, `SessionExpiryNotifier`, `AppRoutes`, & override Material 3 `navigationBarTheme`), ditambah keputusan **`A2`** (*Explicit Refresh-Then-Logout* agar 0 token yatim di MySQL) dan **`B2`** (pecah pengiriman menjadi 2 Sub-PR: `E1-S2b-1` Core & Auth Pages `Part of #5` ➔ `E1-S2b-2` Shell, Router, Goldens, & E2E Mailtrap `Closes #5`). Siap masuk `/prototype`.
- **2026-12-05 (Audit `/review` Sub-PR 2.1 `E1-S2b-1` Lulus):** Lulus *Hard-Block* & Adversarial Re-Check 3-Lensa (`CLEAN`): `flutter analyze` 0 issues, `116/116` tes `flutter test` lulus, `flutter build web` exit code `0`, 0 `Color(0x` hardcoded, 0 `print`/`debugPrint`, seluruh halaman `< 250` baris. Tambalan hardening selesai: `postReadEpoch` di `AuthSessionCubit.bootstrap()` anti-freeze KeyStore self-heal, guard `targetEpoch` per-`await` di `SecureTokenStorage.clearTokens()` & `_writePair()`, A2 refresh-then-logout untuk `401 UNAUTHORIZED` saat `accessToken` kosong, `4A` pembersihan token pada `422` `/auth/refresh` & `403`/`422` bootstrap, preservasi `notice` saat `retryBootstrap()`, `_isSameOrigin` ketat saat `baseUrl` kosong, `_isPublicBypass` path boundary + `handler.reject()`, serta `Wrap` countdown `ResetPasswordPage` anti-overflow `2.0x`. Siap Sub-PR 1 (`Part of #5`) ➔ lanjut ke Sub-PR 2 (`E1-S2b-2`).
