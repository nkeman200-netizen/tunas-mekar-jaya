import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/network/auth_interceptor.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_form_page.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_list_page.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/pages/help_center_page.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/pages/edit_profile_page.dart';

import '../fixtures/profile_address_help_fixtures.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}
class _MockHealthRepo extends Mock implements HealthRepository {}
class _MockProfileRepo extends Mock implements ProfileRepository {}
class _MockAddressRepo extends Mock implements AddressRepository {}
class _MockHelpRepo extends Mock implements HelpRepository {}
class _MockUrlLauncher extends Mock implements UrlLauncherService {}
class _FakeTokenStorage extends Fake implements TokenStorage {
  String? accessToken;
  String? refreshToken;

  @override
  int get sessionEpoch => 0;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> clearTokens() async {
    accessToken = null;
    refreshToken = null;
  }
}

void main() {
  late _MockProfileRepo profileRepo;
  late _MockAddressRepo addressRepo;
  late _MockHelpRepo helpRepo;
  late _MockUrlLauncher urlLauncher;

  const customerUser = AuthUser(
    id: 15,
    name: 'Dewi Anggrek',
    email: 'dewi.anggrek@example.com',
    phone: '6281299990001',
    role: AuthUserRole.customer,
    isActive: true,
    createdAt: '2026-12-04T10:00:00+07:00',
  );

  const helpInfo = StoreHelpInfo(
    storeName: 'Tunas Mekar Jaya',
    whatsappNumber: '6281200000000',
    whatsappUrl: 'https://wa.me/6281200000000',
    storeAddress: 'Cilacap, Jawa Tengah',
  );

  setUpAll(() {
    registerFallbackValue(
      const AddressUpsertInput(
        recipientName: 'Fallback',
        recipientPhone: '08123456789',
        provinceId: 10,
        cityId: 101,
        subdistrictId: 1001,
        fullAddress: 'Jl. Anggrek No. 12',
      ),
    );
  });

  setUp(() {
    profileRepo = _MockProfileRepo();
    addressRepo = _MockAddressRepo();
    helpRepo = _MockHelpRepo();
    urlLauncher = _MockUrlLauncher();
  });

  group('EditProfilePage Widget Tests', () {
    testWidgets('menampilkan email read-only, menyimpan update, dan memicu onSuccess', (tester) async {
      const updated = AuthUser(
        id: 15,
        name: 'Dewi Mekar',
        email: 'dewi.anggrek@example.com',
        phone: null,
        role: AuthUserRole.customer,
        isActive: true,
        createdAt: '2026-12-04T10:00:00+07:00',
      );
      when(() => profileRepo.updateProfile(name: 'Dewi Mekar', phone: null))
          .thenAnswer((_) async => const ApiSuccess(updated));

      AuthUser? callbackUser;
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<EditProfileCubit>(
            create: (_) => EditProfileCubit(profileRepo),
            child: EditProfilePage(
              initialUser: customerUser,
              onSuccess: (user) => callbackUser = user,
            ),
          ),
        ),
      );

      expect(find.text('dewi.anggrek@example.com'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('edit_profile_name_field')), 'Dewi Mekar');
      await tester.enterText(find.byKey(const Key('edit_profile_phone_field')), '');
      await tester.tap(find.byKey(const Key('edit_profile_submit_btn')));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(callbackUser, updated);
    });
  });

  group('AddressListPage & AddressFormPage Widget Tests', () {
    testWidgets('AddressListPage menampilkan empty state dan kuota 10/10 menonaktifkan tombol tambah', (tester) async {
      when(() => addressRepo.listAddresses()).thenAnswer((_) async => const ApiSuccess<List<UserAddress>>([]));

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: BlocProvider<AddressListCubit>(
            create: (_) => AddressListCubit(addressRepo)..loadAddresses(),
            child: AddressListPage(
              onAddAddress: () {},
              onEditAddress: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('Belum Ada Alamat Tersimpan'), findsOneWidget);

      // Uji batas maksimal 10/10
      final tenAddresses = List.generate(
        10,
        (i) => UserAddressModel.fromJson(
          ProfileAddressHelpFixtures.addressJson(id: i + 1, label: 'Alamat ${i + 1}', isDefault: i == 0),
        ),
      );
      when(() => addressRepo.listAddresses()).thenAnswer((_) async => ApiSuccess(tenAddresses));

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: BlocProvider<AddressListCubit>(
            create: (_) => AddressListCubit(addressRepo)..loadAddresses(),
            child: AddressListPage(
              onAddAddress: () {},
              onEditAddress: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('10 / 10'), findsOneWidget);
      final addBtn = tester.widget<ElevatedButton>(find.byKey(const Key('address_list_add_btn')));
      expect(addBtn.onPressed, isNull);
    });

    testWidgets('AddressListPage mendukung aksi Jadikan Utama dan dialog konfirmasi Hapus', (tester) async {
      final addr1 = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 1, label: 'Rumah', isDefault: true),
      );
      final addr2 = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 2, label: 'Kantor', isDefault: false),
      );
      when(() => addressRepo.listAddresses()).thenAnswer((_) async => ApiSuccess([addr1, addr2]));
      when(() => addressRepo.setDefaultAddress(2)).thenAnswer((_) async => ApiSuccess(addr2));
      when(() => addressRepo.deleteAddress(2)).thenAnswer((_) async => const ApiSuccess<void>(null));

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AddressListCubit>(
            create: (_) => AddressListCubit(addressRepo)..loadAddresses(),
            child: AddressListPage(
              onAddAddress: () {},
              onEditAddress: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('address_set_default_2')));
      await tester.pumpAndSettle();
      verify(() => addressRepo.setDefaultAddress(2)).called(1);

      await tester.tap(find.byKey(const Key('address_delete_2')));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Alamat'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Hapus'),
        ),
      );
      await tester.pumpAndSettle();
      verify(() => addressRepo.deleteAddress(2)).called(1);
    });

    testWidgets('AddressFormPage mode Edit alamat utama mengunci switch is_default', (tester) async {
      final defaultAddr = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 1, isDefault: true),
      );
      when(() => addressRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => addressRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      when(() => addressRepo.fetchSubdistricts(101, provinceId: 10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AddressFormCubit>(
            create: (_) => AddressFormCubit(addressRepo)
              ..initializeEdit(addressId: 1, initialAddress: defaultAddr),
            child: AddressFormPage(
              isEditMode: true,
              onSaved: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      final defaultSwitch = tester.widget<SwitchListTile>(find.byKey(const Key('address_form_default_switch')));
      expect(defaultSwitch.onChanged, isNull);
      expect(find.textContaining('Alamat utama tidak dapat dinonaktifkan langsung'), findsOneWidget);
    });
  });

  group('HelpCenterPage & GoRouter Guards (E1-S3b)', () {
    testWidgets('HelpCenterPage tetap menampilkan FAQ saat API store/help gagal & fallback Salin Nomor saat launcher gagal', (tester) async {
      when(() => helpRepo.fetchStoreHelp()).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(message: 'Layanan sementara sibuk', statusCode: 503),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: BlocProvider<HelpCubit>(
            create: (_) => HelpCubit(helpRepo)..loadStoreHelp(),
            child: HelpCenterPage(urlLauncherService: urlLauncher),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('Pertanyaan Umum (FAQ)'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Saat loaded dan launcher mengembalikan false -> muncul fallback snackbar salin nomor
      when(() => helpRepo.fetchStoreHelp()).thenAnswer((_) async => const ApiSuccess(helpInfo));
      when(() => urlLauncher.launchExternalUrl(helpInfo.whatsappUrl)).thenAnswer((_) async => false);

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: BlocProvider<HelpCubit>(
            create: (_) => HelpCubit(helpRepo)..loadStoreHelp(),
            child: HelpCenterPage(urlLauncherService: urlLauncher),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.text('6281200000000'), findsOneWidget);
      await tester.tap(find.byKey(const Key('help_whatsapp_launch_btn')));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );

      expect(find.textContaining('Salin Nomor'), findsWidgets);
    });

    testWidgets('GoRouter: Guest boleh buka /help, Guest ditolak dari /account/addresses/12/edit ke login redirect', (tester) async {
      final authRepo = _MockAuthRepo();
      final healthRepo = _MockHealthRepo();
      final tokenStorage = _FakeTokenStorage();
      final notifier = SessionExpiryNotifier();
      addTearDown(notifier.dispose);

      when(() => authRepo.logout()).thenAnswer((_) async {});
      when(() => helpRepo.fetchStoreHelp()).thenAnswer((_) async => const ApiSuccess(helpInfo));

      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('guest_help_route'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          tokenStorage: tokenStorage,
          sessionExpiryNotifier: notifier,
          profileRepository: profileRepo,
          addressRepository: addressRepo,
          helpRepository: helpRepo,
          urlLauncherService: urlLauncher,
          minSplashDuration: Duration.zero,
          initialLocation: '/help',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HelpCenterPage), findsOneWidget);
      expect(find.text('6281200000000'), findsOneWidget);

      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('guest_protected_address_edit_route'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          tokenStorage: tokenStorage,
          sessionExpiryNotifier: notifier,
          profileRepository: profileRepo,
          addressRepository: addressRepo,
          helpRepository: helpRepo,
          urlLauncherService: urlLauncher,
          minSplashDuration: Duration.zero,
          initialLocation: '/account/addresses/12/edit',
        ),
      );
      await tester.pumpAndSettle();

      // Guest wajib diblokir ke halaman Login (bukan masuk ke form edit alamat!)
      expect(find.text('Masuk ke Akun'), findsOneWidget);
    });

    testWidgets('GoRouter: Customer update profil di /account/edit-profile menyinkronkan AccountTabView', (tester) async {
      final authRepo = _MockAuthRepo();
      final healthRepo = _MockHealthRepo();
      final tokenStorage = _FakeTokenStorage()
        ..accessToken = 'valid-token'
        ..refreshToken = 'valid-refresh';
      final notifier = SessionExpiryNotifier();
      addTearDown(notifier.dispose);

      const updatedUser = AuthUser(
        id: 15,
        name: 'Dewi Mekar Sari',
        email: 'dewi.anggrek@example.com',
        phone: '6281299990001',
        role: AuthUserRole.customer,
        isActive: true,
        createdAt: '2026-12-04T10:00:00+07:00',
      );

      when(() => authRepo.logout()).thenAnswer((_) async {});
      when(() => authRepo.fetchCurrentUser()).thenAnswer((_) async => const ApiSuccess(customerUser));
      when(() => profileRepo.updateProfile(name: 'Dewi Mekar Sari', phone: '6281299990001'))
          .thenAnswer((_) async => const ApiSuccess(updatedUser));

      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('customer_edit_profile_sync'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          tokenStorage: tokenStorage,
          sessionExpiryNotifier: notifier,
          profileRepository: profileRepo,
          addressRepository: addressRepo,
          helpRepository: helpRepo,
          urlLauncherService: urlLauncher,
          minSplashDuration: Duration.zero,
          initialLocation: '/account',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dewi Anggrek'), findsOneWidget);
      await tester.tap(find.text('Edit Profil'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('edit_profile_name_field')), 'Dewi Mekar Sari');
      await tester.tap(find.byKey(const Key('edit_profile_submit_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Dewi Mekar Sari'), findsOneWidget);
    });

    testWidgets('AddressFormPage alur picker wilayah cascading + retry initial error + Guest ke Bantuan & DI AuthInterceptor', (tester) async {
      // 1. Verifikasi DI production memasang AuthInterceptor dan mengembalikan semua repo
      final tokenStorage = _FakeTokenStorage();
      final notifier = SessionExpiryNotifier();
      addTearDown(notifier.dispose);
      final deps = AppAuthDependencies.create(
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: notifier,
        minSplashDuration: Duration.zero,
      );
      addTearDown(
        () => deps.dispose(closeSessionCubit: true, disposeNotifier: false),
      );
      expect(
        deps.dioClient.dio.interceptors.whereType<AuthInterceptor>(),
        isNotEmpty,
      );

      // 2. Interaksi RegionPickerSheet 3-tingkat hingga submit
      final savedAddr = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 21),
      );
      when(() => addressRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => addressRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      when(() => addressRepo.fetchSubdistricts(101, provinceId: 10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );
      when(() => addressRepo.createAddress(any())).thenAnswer(
        (_) async => ApiSuccess(savedAddr),
      );

      var savedTriggered = false;
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AddressFormCubit>(
            create: (_) => AddressFormCubit(addressRepo)..initializeCreate(),
            child: AddressFormPage(
              isEditMode: false,
              onSaved: () => savedTriggered = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('address_form_province_picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('JAWA TENGAH').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('address_form_city_picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('KAB. CILACAP').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('address_form_subdistrict_picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CILACAP SELATAN').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Nama Penerima'), 'Dewi Anggrek');
      await tester.enterText(find.widgetWithText(TextFormField, 'Nomor Telepon Penerima'), '081299990001');
      await tester.enterText(find.widgetWithText(TextFormField, 'Alamat Lengkap'), 'Jl. Anggrek No. 12, RT 02 RW 04');
      await tester.ensureVisible(find.byKey(const Key('address_form_submit_btn')));
      await tester.tap(find.byKey(const Key('address_form_submit_btn')));
      await tester.pumpAndSettle();

      expect(savedTriggered, isTrue);

      // 3. Initial load error menampilkan tombol Coba Lagi dan retry memulihkan data
      var loadAttempt = 0;
      when(() => addressRepo.getAddressById(7)).thenAnswer((_) async {
        loadAttempt++;
        if (loadAttempt == 1) {
          return const ApiError(NetworkFailure(message: 'Jaringan terputus'));
        }
        return ApiSuccess(savedAddr);
      });
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: BlocProvider<AddressFormCubit>(
            create: (_) => AddressFormCubit(addressRepo)
              ..initializeEdit(addressId: 7, initialAddress: null),
            child: AddressFormPage(
              isEditMode: true,
              editAddressId: 7,
              onSaved: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('address_form_retry_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('address_form_retry_btn')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Nama Penerima'), findsOneWidget);

      // 4. Guest mengetuk Pusat Bantuan dari tab Akun membuka HelpCenterPage
      final authRepo = _MockAuthRepo();
      final healthRepo = _MockHealthRepo();
      when(() => authRepo.logout()).thenAnswer((_) async {});
      when(() => helpRepo.fetchStoreHelp()).thenAnswer((_) async => const ApiSuccess(helpInfo));
      await tester.pumpWidget(
        TunasMekarJayaApp(
          key: const ValueKey('guest_account_help_nav'),
          healthRepository: healthRepo,
          authRepository: authRepo,
          tokenStorage: _FakeTokenStorage(),
          sessionExpiryNotifier: notifier,
          profileRepository: profileRepo,
          addressRepository: addressRepo,
          helpRepository: helpRepo,
          urlLauncherService: urlLauncher,
          minSplashDuration: Duration.zero,
          initialLocation: '/account',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pusat Bantuan (FAQ & WhatsApp)'));
      await tester.pumpAndSettle();
      expect(find.byType(HelpCenterPage), findsOneWidget);
    });
  });
}
