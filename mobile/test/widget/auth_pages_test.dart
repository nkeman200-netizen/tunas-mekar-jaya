import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/change_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/login_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/register_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/reset_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/splash_page.dart';

import '../fixtures/auth_responses.dart';

class _MockLoginCubit extends MockCubit<LoginState> implements LoginCubit {}

class _MockRegisterCubit extends MockCubit<RegisterState> implements RegisterCubit {}

class _MockForgotPasswordCubit extends MockCubit<ForgotPasswordState>
    implements ForgotPasswordCubit {}

class _MockResetPasswordCubit extends MockCubit<ResetPasswordState>
    implements ResetPasswordCubit {}

class _MockChangePasswordCubit extends MockCubit<ChangePasswordState>
    implements ChangePasswordCubit {}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    themeMode: ThemeMode.light,
    home: child,
  );
}

void main() {
  group('6 Auth Pages Widget Tests (Visual Contract + Security Invariants)', () {
    testWidgets('SplashPage renders official logo asset & tagline without Mulai button or offline blocker (1A, DEC-9, Opsi B)', (tester) async {
      await tester.pumpWidget(_wrap(const SplashPage()));

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Tunas Mekar Jaya'), findsOneWidget);
      expect(
        find.text('Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya'),
        findsOneWidget,
      );
      expect(find.text('Mulai'), findsNothing);
      expect(find.text('Coba Lagi'), findsNothing);
    });

    testWidgets('LoginPage enforces single back arrow, password keyboard hygiene, 422 fieldErrors, and loading lock', (tester) async {
      final cubit = _MockLoginCubit();
      const failureState = LoginFailure(
        ValidationFailure(
          message: 'Email atau kata sandi salah. Periksa kembali datamu.',
          fieldErrors: {'email': 'Format email tidak valid.'},
        ),
      );
      whenListen(
        cubit,
        Stream<LoginState>.fromIterable([failureState]),
        initialState: failureState,
      );

      var backTapped = false;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<LoginCubit>.value(
            value: cubit,
            child: LoginPage(onBack: () => backTapped = true),
          ),
        ),
      );

      expect(find.text('Kembali ke Beranda'), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      expect(backTapped, isTrue);

      expect(find.text('Format email tidak valid.'), findsOneWidget);
      expect(find.text('Email atau kata sandi salah. Periksa kembali datamu.'), findsOneWidget);

      final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      final passwordField = textFields.firstWhere((f) => f.obscureText);
      expect(passwordField.autocorrect, isFalse);
      expect(passwordField.enableSuggestions, isFalse);

      // Verify Loading double-submit lock
      final loadingCubit = _MockLoginCubit();
      whenListen(
        loadingCubit,
        Stream<LoginState>.fromIterable([const LoginLoading()]),
        initialState: const LoginLoading(),
      );
      await tester.pumpWidget(
        _wrap(
          BlocProvider<LoginCubit>.value(
            value: loadingCubit,
            child: const LoginPage(),
          ),
        ),
      );

      final submitBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitBtn.onPressed, isNull);
    });

    testWidgets('RegisterPage renders heading Buat Akun with ONLY 3 fields (no WA/phone & no role text)', (tester) async {
      final cubit = _MockRegisterCubit();
      whenListen(
        cubit,
        Stream<RegisterState>.fromIterable([const RegisterInitial()]),
        initialState: const RegisterInitial(),
      );

      await tester.pumpWidget(
        _wrap(
          BlocProvider<RegisterCubit>.value(
            value: cubit,
            child: const RegisterPage(),
          ),
        ),
      );

      expect(find.text('Buat Akun'), findsOneWidget);
      expect(find.textContaining('Pembeli'), findsNothing);
      expect(find.textContaining('WhatsApp'), findsNothing);
      expect(find.text('Kembali ke Beranda'), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(3));
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
    });

    testWidgets('ForgotPasswordPage renders clean single intro without redundant green sent banner', (tester) async {
      final cubit = _MockForgotPasswordCubit();
      whenListen(
        cubit,
        Stream<ForgotPasswordState>.fromIterable([const ForgotPasswordInitial()]),
        initialState: const ForgotPasswordInitial(),
      );

      await tester.pumpWidget(
        _wrap(
          BlocProvider<ForgotPasswordCubit>.value(
            value: cubit,
            child: const ForgotPasswordPage(),
          ),
        ),
      );

      expect(find.text('Lupa Kata Sandi'), findsOneWidget);
      expect(find.textContaining('telah dikirim'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'Kirim Kode OTP'), findsOneWidget);
      expect(find.text('Sudah punya kode OTP? Masukkan di sini'), findsOneWidget);
    });

    testWidgets('ResetPasswordPage renders green confirmation banner, live 10m TTL & 60s resend cooldown, and active resend link at 0', (tester) async {
      final cubit = _MockResetPasswordCubit();
      const countdownState = ResetPasswordState(
        showOtpSentBanner: true,
        ttlSeconds: 585, // 09:45
        resendCooldownSeconds: 45, // 00:45
      );
      whenListen(
        cubit,
        Stream<ResetPasswordState>.fromIterable([countdownState]),
        initialState: countdownState,
      );

      await tester.pumpWidget(
        _wrap(
          BlocProvider<ResetPasswordCubit>.value(
            value: cubit,
            child: const ResetPasswordPage(initialEmail: 'rina.kusuma@mail.id'),
          ),
        ),
      );

      expect(find.textContaining('kode OTP 6 digit telah dikirim'), findsOneWidget);
      expect(find.text('Berlaku 09:45'), findsOneWidget);
      expect(find.text('Kirim ulang dalam 00:45'), findsOneWidget);
      expect(find.textContaining('15 menit'), findsNothing);
      expect(find.textContaining('angka tabular'), findsNothing);

      // When cooldown reaches 0, active "Kirim Ulang Kode" link appears and triggers resendOtp
      final readyCubit = _MockResetPasswordCubit();
      const readyState = ResetPasswordState(
        showOtpSentBanner: true,
        ttlSeconds: 540,
        resendCooldownSeconds: 0,
      );
      whenListen(
        readyCubit,
        Stream<ResetPasswordState>.fromIterable([readyState]),
        initialState: readyState,
      );
      when(() => readyCubit.resendOtp(email: 'rina.kusuma@mail.id'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrap(
          BlocProvider<ResetPasswordCubit>.value(
            value: readyCubit,
            child: const ResetPasswordPage(initialEmail: 'rina.kusuma@mail.id'),
          ),
        ),
      );

      final resendLink = find.widgetWithText(TextButton, 'Kirim Ulang Kode');
      expect(resendLink, findsOneWidget);
      expect(tester.getSize(resendLink).height, greaterThanOrEqualTo(44));
      await tester.tap(resendLink);
      verify(() => readyCubit.resendOtp(email: 'rina.kusuma@mail.id')).called(1);

      // Verify OTP field enforces autocorrect: false & enableSuggestions: false (W4)
      final otpFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      final otpTextField = otpFields.firstWhere((f) => f.keyboardType == TextInputType.number);
      expect(otpTextField.autocorrect, isFalse);
      expect(otpTextField.enableSuggestions, isFalse);
    });

    testWidgets('ChangePasswordPage displays 422 current_password error and locks button while Loading', (tester) async {
      final cubit = _MockChangePasswordCubit();
      const errorState = ChangePasswordFailure(
        ValidationFailure(
          message: 'Kata sandi saat ini tidak sesuai.',
          fieldErrors: {'current_password': 'Kata sandi saat ini salah.'},
        ),
      );
      whenListen(
        cubit,
        Stream<ChangePasswordState>.fromIterable([errorState]),
        initialState: errorState,
      );

      await tester.pumpWidget(
        _wrap(
          BlocProvider<ChangePasswordCubit>.value(
            value: cubit,
            child: const ChangePasswordPage(),
          ),
        ),
      );

      expect(find.text('Ubah Kata Sandi'), findsOneWidget);
      expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Simpan Kata Sandi'), findsOneWidget);

      // Verify Loading locks primary CTA AND disables password visibility toggles
      final loadingCubit = _MockChangePasswordCubit();
      whenListen(
        loadingCubit,
        Stream<ChangePasswordState>.fromIterable([const ChangePasswordLoading()]),
        initialState: const ChangePasswordLoading(),
      );

      await tester.pumpWidget(
        _wrap(
          BlocProvider<ChangePasswordCubit>.value(
            value: loadingCubit,
            child: const ChangePasswordPage(),
          ),
        ),
      );

      final submitBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitBtn.onPressed, isNull);
      final toggleButtons = tester.widgetList<IconButton>(find.byType(IconButton)).toList();
      expect(toggleButtons, hasLength(2));
      expect(toggleButtons.every((b) => b.onPressed == null), isTrue);
    });

    testWidgets('ResetPasswordPage countdown Wrap avoids RenderFlex overflow at 2.0x text scale on 402px width', (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cubit = _MockResetPasswordCubit();
      const state = ResetPasswordState(
        showOtpSentBanner: true,
        ttlSeconds: 585,
        resendCooldownSeconds: 45,
      );
      whenListen(
        cubit,
        Stream<ResetPasswordState>.fromIterable([state]),
        initialState: state,
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            theme: AppTheme.light,
            themeMode: ThemeMode.light,
            home: BlocProvider<ResetPasswordCubit>.value(
              value: cubit,
              child: const ResetPasswordPage(initialEmail: 'rina.kusuma@mail.id'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Berlaku 09:45'), findsOneWidget);
      expect(find.text('Kirim ulang dalam 00:45'), findsOneWidget);
    });

    testWidgets('Auth form pages validate, dispatch submit to Cubits, and fire BlocConsumer success callbacks', (tester) async {
      final sampleUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

      // 1. LoginPage submit & onLoginSuccess
      final loginCubit = _MockLoginCubit();
      whenListen(
        loginCubit,
        Stream<LoginState>.fromIterable([const LoginInitial(), LoginSuccess(sampleUser)]),
        initialState: const LoginInitial(),
      );
      when(() => loginCubit.submit(
            email: 'dewi@mail.id',
            password: 'Password#123',
          )).thenAnswer((_) async {});

      AuthUser? loggedInUser;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<LoginCubit>.value(
            value: loginCubit,
            child: LoginPage(onLoginSuccess: (user) => loggedInUser = user),
          ),
        ),
      );

      final loginInputs = find.byType(TextFormField);
      await tester.enterText(loginInputs.at(0), 'dewi@mail.id');
      await tester.enterText(loginInputs.at(1), 'Password#123');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pump();

      verify(() => loginCubit.submit(email: 'dewi@mail.id', password: 'Password#123')).called(1);
      expect(loggedInUser, sampleUser);

      // 2. RegisterPage submit & onRegisterSuccess
      final registerCubit = _MockRegisterCubit();
      whenListen(
        registerCubit,
        Stream<RegisterState>.fromIterable([const RegisterInitial(), RegisterSuccess(sampleUser)]),
        initialState: const RegisterInitial(),
      );
      when(() => registerCubit.submit(
            name: 'Dewi Anggrek',
            email: 'dewi@mail.id',
            password: 'Password#123',
          )).thenAnswer((_) async {});

      AuthUser? registeredUser;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<RegisterCubit>.value(
            value: registerCubit,
            child: RegisterPage(onRegisterSuccess: (user) => registeredUser = user),
          ),
        ),
      );

      final regInputs = find.byType(TextFormField);
      await tester.enterText(regInputs.at(0), 'Dewi Anggrek');
      await tester.enterText(regInputs.at(1), 'dewi@mail.id');
      await tester.enterText(regInputs.at(2), 'Password#123');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Daftar'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
      await tester.pump();

      verify(() => registerCubit.submit(
            name: 'Dewi Anggrek',
            email: 'dewi@mail.id',
            password: 'Password#123',
          )).called(1);
      expect(registeredUser, sampleUser);

      // 3. ForgotPasswordPage submit & onOtpSent
      final forgotCubit = _MockForgotPasswordCubit();
      whenListen(
        forgotCubit,
        Stream<ForgotPasswordState>.fromIterable([
          const ForgotPasswordInitial(),
          const ForgotPasswordSuccess(email: 'dewi@mail.id'),
        ]),
        initialState: const ForgotPasswordInitial(),
      );
      when(() => forgotCubit.submit(email: 'dewi@mail.id')).thenAnswer((_) async {});

      String? otpSentEmail;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<ForgotPasswordCubit>.value(
            value: forgotCubit,
            child: ForgotPasswordPage(onOtpSent: (email) => otpSentEmail = email),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'dewi@mail.id');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Kirim Kode OTP'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Kirim Kode OTP'));
      await tester.pump();

      verify(() => forgotCubit.submit(email: 'dewi@mail.id')).called(1);
      expect(otpSentEmail, 'dewi@mail.id');

      // 4. ResetPasswordPage submit & onResetSuccess
      final resetCubit = _MockResetPasswordCubit();
      whenListen(
        resetCubit,
        Stream<ResetPasswordState>.fromIterable([
          const ResetPasswordState(),
          const ResetPasswordState(status: ResetPasswordStatus.success),
        ]),
        initialState: const ResetPasswordState(),
      );
      when(() => resetCubit.submit(
            email: 'dewi@mail.id',
            otp: '482910',
            newPassword: 'SandiBaru#123',
          )).thenAnswer((_) async {});

      var resetSucceeded = false;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<ResetPasswordCubit>.value(
            value: resetCubit,
            child: ResetPasswordPage(
              initialEmail: 'dewi@mail.id',
              onResetSuccess: () => resetSucceeded = true,
            ),
          ),
        ),
      );

      final resetInputs = find.byType(TextFormField);
      await tester.enterText(resetInputs.at(1), '482910');
      await tester.enterText(resetInputs.at(2), 'SandiBaru#123');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Simpan Kata Sandi Baru'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan Kata Sandi Baru'));
      await tester.pump();

      verify(() => resetCubit.submit(
            email: 'dewi@mail.id',
            otp: '482910',
            newPassword: 'SandiBaru#123',
          )).called(1);
      expect(resetSucceeded, isTrue);

      // 5. ChangePasswordPage submit & onSuccess
      final changeCubit = _MockChangePasswordCubit();
      whenListen(
        changeCubit,
        Stream<ChangePasswordState>.fromIterable([
          const ChangePasswordInitial(),
          const ChangePasswordSuccess(),
        ]),
        initialState: const ChangePasswordInitial(),
      );
      when(() => changeCubit.submit(
            currentPassword: 'Password#123',
            newPassword: 'SandiBaru#123',
          )).thenAnswer((_) async {});

      var changeSucceeded = false;
      await tester.pumpWidget(
        _wrap(
          BlocProvider<ChangePasswordCubit>.value(
            value: changeCubit,
            child: ChangePasswordPage(onSuccess: () => changeSucceeded = true),
          ),
        ),
      );

      final changeInputs = find.byType(TextFormField);
      await tester.enterText(changeInputs.at(0), 'Password#123');
      await tester.enterText(changeInputs.at(1), 'SandiBaru#123');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Simpan Kata Sandi'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan Kata Sandi'));
      await tester.pump();

      verify(() => changeCubit.submit(
            currentPassword: 'Password#123',
            newPassword: 'SandiBaru#123',
          )).called(1);
      expect(changeSucceeded, isTrue);
    });
  });
}
