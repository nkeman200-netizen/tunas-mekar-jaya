# [TECH SPEC] [FEAT] Issue #45: Mobile Flutter Sinkronisasi Device Token FCM, Badge App Bar, Notification Inbox, & Deep-Link Navigasi (`E3-S1b`)
- **Target GitHub Issue:** `#45`
- **Branch Terkait:** `feature/issue-45-mobile-fcm-notifications-inbox`
- **Traceability (`PRD.md`):** `[Covers: FR-26, RULE-10, RULE-11, RULE-15]`
- **Arsip Permanen:** `docs/specs/issue-45-feat-mobile-fcm-notifications-inbox.md`

---

## 1. Ringkasan Arsitektur & Resolusi Adversarial Plan Review (`F1`–`F7`)
1. **Graceful `PushTokenProvider` + `DeviceTokenSyncCoordinator` & Logout Guard (`F1`, `F2`, `F6`):**
   - `PushTokenProvider` (`NoopPushTokenProvider` bawaan tanpa `google-services.json`, anti-crash startup & build APK) menyediakan `getToken()`, `onTokenRefresh`, `platform` (`android | ios | web | other` — seluruh platform desktop/lainnya dipetakan ke `'other'`), dan `getDeviceName()`.
   - `DeviceTokenSyncCoordinator` memvalidasi token (`/^\S{32,512}$/` tanpa control char), memangkas `device_name` maks `100` char tanpa control char, **tidak pernah menulis token mentah ke log**, dan menyimpan `(_lastSyncedUserId, _lastSyncedToken, _syncSeq)` agar `updateAuthenticatedUser()` (Edit Profil) tidak memicu `POST /api/v1/device-tokens` berulang dan hasil terlambat pasca logout diabaikan.
   - **Wiring `AppAuthDependencies.create()` (`F1`):** Menggunakan `Future<void> Function()? beforeLogoutCallback;` holder sebelum `AuthSessionCubit` dibuat (sejajar pola `cubitHolder`), mengikatnya ke `() => tokenCoordinator.deactivateCurrentToken()`, dan meneruskan ke `AuthSessionCubit(onBeforeLogout: ...)`. Pada `AuthSessionCubit.logout()`, pemanggilan `await _onBeforeLogout?.call().timeout(const Duration(seconds: 3));` dibungkus `try/catch` agar tombol *Keluar* tidak pernah macet atau gagal meski jaringan lambat/offline atau access token baru kedaluwarsa.
2. **Global `UnreadNotificationsCubit` Anti-Stale & Cooldown (`F2`):**
   - Menyimpan `unreadCount`, `userId`, `_seq` counter, `_isLoading`, dan `_lastFetchedAt`.
   - Setiap mutasi lokal (`applyUnreadCount(int)` hasil `PATCH /read`/`read-all`, `markAllZero()`, atau `reset()`) menaikkan `_seq` sehingga respons `GET /notifications/unread-count` yang datang terlambat **tidak pernah menimpa** angka terbaru.
   - `refreshIfDue()` pada `AppLifecycleState.resumed` menerapkan *cooldown* **15 detik** & guard `_isLoading` untuk mencegah spam `429 Rate Limit`.
   - Sinkronisasi awal dijalankan di `_TunasMekarJayaAppState.initState()` jika sesi awal sudah `AuthSessionAuthenticated`, dan langsung `reset()` setiap sesi berubah ke `AuthSessionGuest` atau berpindah `user.id`. Badge lonceng di `CustomerShellPage` terkunci `0` untuk `Guest`.
3. **Kotak Masuk Notifikasi (`NotificationsInboxPage`), Pagination Tab `Belum Dibaca`, & Role-Scoped Deep-Link (`F3`, `F4`):**
   - `_guardRedirect` di `AppRouter` mengizinkan `user.isAdmin` mengakses `AppRoutes.notifications` (sambil tetap memblokir `/admin/owner/*` untuk `Staff` dan seluruh `/admin/*` untuk `Customer`/`Guest`).
   - Tombol back `NotificationsInboxPage`: `context.canPop() ? context.pop() : context.go(isAdmin ? AppRoutes.admin : AppRoutes.home)`.
   - **`resolveNotificationTargetRoute({required AuthUserRole role, required NotificationItem item})` (`F3`):** DILARANG passthrough string `deep_link` mentah; hanya memetakan ke konstanta kanonik `AppRoutes.*` berdasarkan `role`, `item.type`, dan `orderId > 0`:
     - `Customer`: `AppRoutes.customerOrderDetailPath(orderId)` jika `orderId != null && orderId > 0`.
     - `Owner`: `AppRoutes.adminOwnerCancellations` jika `item.type == 'cancellation_requested'` atau `item.data?.deepLink == AppRoutes.adminOwnerCancellations`; selain itu `AppRoutes.adminOrderDetailPath(orderId)` jika `orderId != null && orderId > 0`.
     - `Staff`: `AppRoutes.adminOrderDetailPath(orderId)` jika `orderId != null && orderId > 0` *(tidak pernah menuju `/admin/owner/cancellations`)*.
   - **Kebijakan Ketuk Kartu & Tab `Belum Dibaca` (`F3`, `F4`):**
     - Ketuk kartu memakai guard `_isNavigatingTap` (anti double-tap); bila `!item.isRead`, panggil `markAsRead(item.id)` terlebih dahulu, lalu lakukan navigasi **best-effort** dengan `context.push(targetRoute)` (jika `PATCH /read` gagal jaringan tetapi `targetRoute != null`, tampilkan pesan ringan via SnackBar sambil tetap membuka halaman tujuan).
     - Pada tab **`Belum Dibaca`**, item yang baru diketuk **tetap dipertahankan di daftar lokal dengan `isRead: true`** sampai user me-refresh atau ganti tab agar *offset pagination* `loadMore()` tidak melompati item berikutnya (`F4`).

---

## 🎨 Kontrak Antarmuka (`DESIGN.md`, `402 × 874 px`, `ThemeMode.light`)
1. **Field Data Sah (`NotificationItem`):** `title`, `body`, `createdAt` (format tanggal lokal murni Dart tanpa package `intl`, `FontFeature.tabularFigures()`), `orderCode` opsional (`tabularFigures`), badge unread (`AppColors.surfaceBotanicalTint` + dot `8 px AppColors.brandSecondary`), badge AppBar lonceng (`> 99 -> '99+'`).
2. **Aksi & State Wajib (5 State `DESIGN.md`):**
   - **Populated:** Kartu datar `1 px AppColors.borderSubtle`, `radiusCard 12 px`, margin `16 px`, jarak antar kartu `12 px`.
   - **Loading:** Skeleton kartu datar berlatar `AppColors.surfaceWarmPaper` saat muat awal, indikator load-more di bawah daftar, tombol *Tandai Semua* nonaktif saat `isMarkingAll`.
   - **Empty:** Ikon `Icons.notifications_none_outlined` + pesan kontekstual (*Belum Ada Notifikasi* vs *Semua Notifikasi Sudah Dibaca*) + CTA *Muat Ulang* / *Tampilkan Semua*.
   - **Error:** Pesan ramah bebas stack trace + tombol *Coba Lagi*.
   - **Disabled:** *Tandai Semua* nonaktif saat `unreadCount == 0` / `isMarkingAll`; item terkunci saat `markingIds.contains(id)`.
3. **Tata Letak `AdminShellPage` `AppBar` (`402 px`, `F7`):** Chip role dibatasi kompak dengan spasi aman di sebelah ikon lonceng `48 × 48 px` (parameter `VoidCallback? onOpenNotifications` opsional agar test eksisting tetap terkompilasi).
4. **Prototype Manifest Penpot (`v2 — Customer App` — Baris 6):**
   - **Nama *Page* Penpot:** `v2 — Customer App`
   - **Daftar *Board/Frame* (`402 × 874 px`):** `B1-05a — Kotak Masuk Notifikasi (Terisi)` (`Semua` & `Belum Dibaca`, dot `#19499F` + tint `#F5F8F5`) dan `B1-05b — Kotak Masuk Notifikasi (Belum Dibaca Kosong)` (`Semua Notifikasi Sudah Dibaca` + CTA `Lihat Semua Notifikasi`), tersambung langsung dari `Ikon Notifikasi` pada `08a`–`08d`.
   - **Play Flow:** Terhubung dalam `1. Customer App (Etalase, Auth, Akun)`.
   - **Status Visual Contract Gate:** `✅ VISUAL CONTRACT: PASS` *(Seluruh frame diaudit via ekspor PNG Penpot).*

---

## 2. Langkah Implementasi *Bottom-Up* & Blast Radius
1. **Lapisan 1 — Domain (`mobile/lib/features/notifications/domain/`):**
   - `notification_entities.dart`, `notifications_repository.dart`, `push_token_provider.dart`, `notification_route_resolver.dart`.
2. **Lapisan 2 — Data & Sync (`mobile/lib/features/notifications/data/`):**
   - `notifications_models.dart` (`page`, `perPage`, `total`, `totalPages`, guard `data` nullable), `notifications_remote_datasource.dart`, `notifications_repository_impl.dart`, `device_token_sync_coordinator.dart`.
3. **Lapisan 3 — Cubits (`mobile/lib/features/notifications/presentation/cubit/`):**
   - `unread_notifications_state.dart`, `unread_notifications_cubit.dart`, `notifications_inbox_state.dart`, `notifications_inbox_cubit.dart`.
4. **Lapisan 4 — UI Widgets & Pages (`mobile/lib/features/notifications/presentation/`):**
   - `widgets/notification_item_card.dart` (formatter waktu pure Dart tanpa `intl` + token `AppColors`), `pages/notifications_inbox_page.dart` (skeleton `surfaceWarmPaper`, 5 state).
5. **Lapisan 5 — Core Wiring & Guard:**
   - `auth_session_cubit.dart`, `customer_shell_page.dart`, `admin_shell_page.dart` (`onOpenNotifications?`), `app_router.dart`, `app.dart` (`AppAuthDependencies` holder, `UnreadNotificationsCubit`, `WidgetsBindingObserver` 15s cooldown), `main.dart`.
6. **Lapisan 6 — Strict TDD Suite:**
   - `test/fixtures/notifications_fixtures.dart`, `test/unit/notifications_models_repo_and_sync_test.dart`, `test/bloc/notifications_cubit_test.dart`, `test/widget/notifications_inbox_and_shell_test.dart`, `test/golden/notifications_inbox_golden_test.dart`.
