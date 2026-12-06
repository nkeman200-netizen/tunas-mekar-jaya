# Tech Spec — Issue #15 (`E2-S2b`): Mobile Flutter Dashboard Operasional, Pengaturan Toko (`Owner`), & Akun Karyawan (`Owner`)

- **Issue:** #15 (`E2-S2b`)
- **Branch:** `feature/issue-15-mobile-admin-ops-settings-staff`
- **Epik:** [e2-s2-admin-dashboard-settings-staff.md](../epics/e2-s2-admin-dashboard-settings-staff.md)
- **Kontrak API (`E2-S2a`):** `GET /api/v1/admin/dashboard`, `GET/PUT /api/v1/admin/store-settings`, `GET/POST/PUT/PATCH /api/v1/admin/staff*` di `docs/api/openapi.json`.

## 1. Arsitektur Feature (`mobile/lib/features/admin_ops/`)
- **Domain:**
  - `admin_dashboard_summary.dart` (`AdminDashboardSummary`, `AdminLowStockProduct`)
  - `store_settings.dart` (`StoreSettings`, `UpdateStoreSettingsInput`)
  - `admin_staff_user.dart` (`AdminStaffUser`, `AdminPaginatedStaff`)
  - `admin_ops_repository.dart` (abstraksi repository)
- **Data:**
  - `admin_ops_models.dart` (parsing JSON 100% selaras OpenAPI `E2-S2a`)
  - `admin_ops_remote_datasource.dart` (Dio 7 endpoint)
  - `admin_ops_repository_impl.dart` (`guardApiCall` + `DioErrorMapper.map`)
- **Presentation Cubits:**
  - `admin_dashboard_cubit.dart` + `admin_dashboard_state.dart`
  - `admin_store_settings_cubit.dart` + `admin_store_settings_state.dart`
  - `admin_staff_cubit.dart` + `admin_staff_state.dart` (seq anti-stale search, `clearMutationFeedback()`, konsistensi status filter)
- **Presentation Pages & Widgets (`< 230` baris/berkas, 0 hardcoded `Color(0x...)`):**
  - `widgets/admin_dashboard_section.dart` (grid 4 metrik tabular + daftar top 5 stok menipis, disisipkan opsional di `AdminShellPage` tanpa merusak golden `admin_staff_shell.png`)
  - `pages/admin_store_settings_page.dart` + `widgets/admin_store_settings_form.dart` (validasi all-or-nothing origin & WA + binding `fieldErrors`)
  - `pages/admin_staff_list_page.dart` + `widgets/admin_staff_card.dart` + `widgets/admin_staff_dialog.dart` (konfirmasi pencabutan sesi instan saat nonaktifkan Staff, empty state murni vs filter)

## 2. Routing & RBAC (`AppRouter`)
- `/admin` (`Staff`, `Owner`): `AdminShellPage` dengan `dashboardSection: BlocProvider<AdminDashboardCubit>(...)`
- `AppRoutes.adminOwnerSettings` (`Owner` only): `AdminStoreSettingsPage`
- `AppRoutes.adminOwnerStaff` (`Owner` only): `AdminStaffListPage`
- Seluruh guard RBAC `AppRouter` (`Staff` ditolak dari `/admin/owner/*` ke `/admin`, `Customer` ke `/home`, `Guest` ke `/login`) tetap utuh 100%.

## 3. Pengujian & Visual Gate
- Unit test parsing JSON & validasi (`test/unit/admin_ops_models_test.dart`)
- BLoC/Cubit test 3 Cubit (`test/bloc/admin_ops_cubits_test.dart`)
- Widget test 3 layar + RBAC (`test/widget/admin_ops_pages_test.dart`)
- 3 Flutter Golden Tests `402×874 px` Light Mode (`test/golden/admin_ops_golden_test.dart`):
  1. `admin_dashboard_loaded.png`
  2. `admin_store_settings_loaded.png`
  3. `admin_staff_list_loaded.png`
