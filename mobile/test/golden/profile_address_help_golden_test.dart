import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_form_page.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_list_page.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_state.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/pages/help_center_page.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_state.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/account_tab_view.dart';

import '../fixtures/auth_responses.dart';
import '../fixtures/profile_address_help_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockAuthSessionCubit extends MockCubit<AuthSessionState>
    implements AuthSessionCubit {}

class _MockEditProfileCubit extends MockCubit<EditProfileState>
    implements EditProfileCubit {}

class _MockAddressListCubit extends MockCubit<AddressListState>
    implements AddressListCubit {}

class _MockAddressFormCubit extends MockCubit<AddressFormState>
    implements AddressFormCubit {}

class _MockHelpCubit extends MockCubit<HelpState> implements HelpCubit {}

class _MockUrlLauncherService extends Mock implements UrlLauncherService {}

void main() {
  late _MockAuthSessionCubit sessionCubit;
  late _MockEditProfileCubit editProfileCubit;
  late _MockAddressListCubit addressListCubit;
  late _MockAddressFormCubit addressFormCubit;
  late _MockHelpCubit helpCubit;
  late _MockUrlLauncherService urlLauncherService;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFontsForGolden();
  });

  setUp(() {
    sessionCubit = _MockAuthSessionCubit();
    editProfileCubit = _MockEditProfileCubit();
    addressListCubit = _MockAddressListCubit();
    addressFormCubit = _MockAddressFormCubit();
    helpCubit = _MockHelpCubit();
    urlLauncherService = _MockUrlLauncherService();
  });

  Widget buildGoldenApp(Widget child) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: child,
    );
  }

  group('E1-S3b Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: 01 EditProfile default', (tester) async {
      configureGoldenViewport(tester);
      final user = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

      whenListen(
        editProfileCubit,
        Stream<EditProfileState>.fromIterable([const EditProfileInitial()]),
        initialState: const EditProfileInitial(),
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<EditProfileCubit>.value(
            value: editProfileCubit,
            child: EditProfilePage(
              initialUser: user,
              onSuccess: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/edit_profile_default.png'),
      );
    });

    testWidgets('golden: 02 AddressList loaded', (tester) async {
      configureGoldenViewport(tester);
      final addresses = [
        UserAddressModel.fromJson(
          ProfileAddressHelpFixtures.addressJson(
            id: 1,
            label: 'Rumah',
            isDefault: true,
          ),
        ),
        UserAddressModel.fromJson(
          ProfileAddressHelpFixtures.addressJson(
            id: 2,
            label: 'Kantor',
            isDefault: false,
          ),
        ),
      ];
      final loaded = AddressListLoaded(addresses: addresses);

      whenListen(
        addressListCubit,
        Stream<AddressListState>.fromIterable([loaded]),
        initialState: loaded,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AddressListCubit>.value(
            value: addressListCubit,
            child: AddressListPage(
              onAddAddress: () {},
              onEditAddress: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/address_list_loaded.png'),
      );
    });

    testWidgets('golden: 03 AddressForm create with regions', (tester) async {
      configureGoldenViewport(tester);
      const state = AddressFormState(
        provinces: [RegionItem(id: 10, name: 'JAWA TENGAH')],
        cities: [RegionItem(id: 101, name: 'KAB. CILACAP')],
        subdistricts: [RegionItem(id: 1001, name: 'CILACAP SELATAN')],
        selectedProvince: RegionItem(id: 10, name: 'JAWA TENGAH'),
        selectedCity: RegionItem(id: 101, name: 'KAB. CILACAP'),
        selectedSubdistrict: RegionItem(id: 1001, name: 'CILACAP SELATAN'),
        isDefault: true,
      );

      whenListen(
        addressFormCubit,
        Stream<AddressFormState>.fromIterable([state]),
        initialState: state,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AddressFormCubit>.value(
            value: addressFormCubit,
            child: AddressFormPage(
              isEditMode: false,
              onSaved: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/address_form_default.png'),
      );
    });

    testWidgets('golden: 04 HelpCenter loaded', (tester) async {
      configureGoldenViewport(tester);
      const loaded = HelpLoaded(
        StoreHelpInfo(
          storeName: 'Tunas Mekar Jaya Florist',
          whatsappNumber: '6281234567890',
          whatsappUrl: 'https://wa.me/6281234567890',
          storeAddress: 'Jl. Tentara Pelajar No. 42, Cilacap, Jawa Tengah',
        ),
      );

      whenListen(
        helpCubit,
        Stream<HelpState>.fromIterable([loaded]),
        initialState: loaded,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<HelpCubit>.value(
            value: helpCubit,
            child: HelpCenterPage(urlLauncherService: urlLauncherService),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/help_center_loaded.png'),
      );
    });

    testWidgets('golden: 05 AccountTab menu lengkap', (tester) async {
      configureGoldenViewport(tester);
      final user = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

      whenListen(
        sessionCubit,
        Stream<AuthSessionState>.fromIterable([AuthSessionAuthenticated(user)]),
        initialState: AuthSessionAuthenticated(user),
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AuthSessionCubit>.value(
            value: sessionCubit,
            child: CustomerShellPage(
              currentIndex: 3,
              onSelectTab: (_) {},
              onOpenCart: () {},
              onOpenNotifications: () {},
              onLogin: (_) {},
              onRegister: (_) {},
              onChangePassword: () {},
              onOpenHelp: () {},
              child: AccountTabView(
                user: user,
                onEditProfile: () {},
                onAddresses: () {},
                onHelp: () {},
                onChangePassword: () {},
                onLogout: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_tab_full_menu.png'),
      );
    });
  });
}
