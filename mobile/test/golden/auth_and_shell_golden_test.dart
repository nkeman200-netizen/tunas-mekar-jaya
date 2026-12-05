import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/login_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/splash_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/shell_placeholder_view.dart';

import '../fixtures/auth_responses.dart';
import '../helpers/golden_test_helper.dart';

class _MockAuthSessionCubit extends MockCubit<AuthSessionState>
    implements AuthSessionCubit {}

class _MockLoginCubit extends MockCubit<LoginState> implements LoginCubit {}

void main() {
  late _MockAuthSessionCubit sessionCubit;
  late _MockLoginCubit loginCubit;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFontsForGolden();
  });

  setUp(() {
    sessionCubit = _MockAuthSessionCubit();
    loginCubit = _MockLoginCubit();
  });

  Widget buildGoldenApp(Widget child) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: BlocProvider<AuthSessionCubit>.value(
        value: sessionCubit,
        child: child,
      ),
    );
  }

  group('Auth & Shell Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: 01 Splash default', (tester) async {
      configureGoldenViewport(tester);

      await tester.pumpWidget(buildGoldenApp(const SplashPage()));
      await tester.runAsync(() async {
        final ctx = tester.element(find.byType(SplashPage));
        await precacheImage(const AssetImage(SplashPage.logoAssetPath), ctx);
      });
      await tester.pump(const Duration(milliseconds: 200));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/splash_default.png'),
      );
    });

    testWidgets('golden: 02 Login default', (tester) async {
      configureGoldenViewport(tester);

      whenListen(
        loginCubit,
        Stream<LoginState>.fromIterable([const LoginInitial()]),
        initialState: const LoginInitial(),
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<LoginCubit>.value(
            value: loginCubit,
            child: const LoginPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/login_default.png'),
      );
    });

    testWidgets('golden: 07b CustomerShell Beranda Guest dengan banner offline (Opsi B)', (tester) async {
      configureGoldenViewport(tester);

      const guestOffline = AuthSessionGuest(isOffline: true);
      whenListen(
        sessionCubit,
        Stream<AuthSessionState>.fromIterable([guestOffline]),
        initialState: guestOffline,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          CustomerShellPage(
            currentIndex: 0,
            onSelectTab: (_) {},
            onOpenCart: () {},
            onOpenNotifications: () {},
            onLogin: (_) {},
            onRegister: (_) {},
            onChangePassword: () {},
            child: const HomeCatalogPreviewBody(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/guest_home_offline_banner.png'),
      );
    });

    testWidgets('golden: 07e CustomerShell Tab Akun GuestPromptView', (tester) async {
      configureGoldenViewport(tester);

      const guest = AuthSessionGuest();
      whenListen(
        sessionCubit,
        Stream<AuthSessionState>.fromIterable([guest]),
        initialState: guest,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          CustomerShellPage(
            currentIndex: 3,
            onSelectTab: (_) {},
            onOpenCart: () {},
            onOpenNotifications: () {},
            onLogin: (_) {},
            onRegister: (_) {},
            onChangePassword: () {},
            child: const HomeCatalogPreviewBody(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/guest_account_prompt.png'),
      );
    });

    testWidgets('golden: 09 AdminShellPage Staff 4 Modul', (tester) async {
      configureGoldenViewport(tester);

      final staffUser = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);
      final authState = AuthSessionAuthenticated(staffUser);
      whenListen(
        sessionCubit,
        Stream<AuthSessionState>.fromIterable([authState]),
        initialState: authState,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          AdminShellPage(
            user: staffUser,
            currentPath: '/admin',
            onSelectModule: (_) {},
            onChangePassword: () {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/admin_staff_shell.png'),
      );
    });
  });
}
