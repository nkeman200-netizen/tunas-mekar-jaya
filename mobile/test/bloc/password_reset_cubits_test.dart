import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_state.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;

  setUp(() {
    repository = _MockAuthRepository();
  });

  group('ForgotPasswordCubit', () {
    blocTest<ForgotPasswordCubit, ForgotPasswordState>(
      'emits [Loading, Success(email)] when OTP request succeeds (auto-navigate to ResetPasswordPage)',
      build: () {
        when(() => repository.forgotPassword(email: 'rina.kusuma@mail.id'))
            .thenAnswer((_) async => const ApiSuccess<void>(null));
        return ForgotPasswordCubit(repository);
      },
      act: (cubit) => cubit.submit(email: '  rina.kusuma@mail.id  '),
      expect: () => const [
        ForgotPasswordLoading(),
        ForgotPasswordSuccess(email: 'rina.kusuma@mail.id'),
      ],
    );

    blocTest<ForgotPasswordCubit, ForgotPasswordState>(
      'emits [Loading, Failure] on 503 SMTP unavailable',
      build: () {
        when(() => repository.forgotPassword(email: 'rina.kusuma@mail.id')).thenAnswer(
          (_) async => const ApiError<void>(
            ServerFailure(
              message: 'Layanan pengiriman email OTP sedang tidak tersedia.',
              code: 'SERVICE_UNAVAILABLE',
              statusCode: 503,
            ),
          ),
        );
        return ForgotPasswordCubit(repository);
      },
      act: (cubit) => cubit.submit(email: 'rina.kusuma@mail.id'),
      expect: () => const [
        ForgotPasswordLoading(),
        ForgotPasswordFailure(
          ServerFailure(
            message: 'Layanan pengiriman email OTP sedang tidak tersedia.',
            code: 'SERVICE_UNAVAILABLE',
            statusCode: 503,
          ),
        ),
      ],
    );
  });

  group('ResetPasswordCubit (Countdown 10 mnt TTL & 60 dtk Cooldown)', () {
    test('starts 600s TTL and 60s resend cooldown when otpJustSent is true and ticks down', () async {
      final cubit = ResetPasswordCubit(
        repository,
        otpJustSent: true,
        tickDuration: const Duration(milliseconds: 20),
      );
      addTearDown(cubit.close);

      expect(cubit.state.showOtpSentBanner, isTrue);
      expect(cubit.state.ttlSeconds, 600);
      expect(cubit.state.resendCooldownSeconds, 60);

      await Future<void>.delayed(const Duration(milliseconds: 55));

      expect(cubit.state.ttlSeconds, lessThan(600));
      expect(cubit.state.resendCooldownSeconds, lessThan(60));
    });

    test('resendOtp does nothing during active cooldown, and triggers forgotPassword + resets timer when cooldown is 0', () async {
      when(() => repository.forgotPassword(email: 'rina.kusuma@mail.id'))
          .thenAnswer((_) async => const ApiSuccess<void>(null));

      final cubit = ResetPasswordCubit(
        repository,
        otpJustSent: false,
        initialTtlSeconds: 0,
        initialResendCooldownSeconds: 0,
        tickDuration: const Duration(seconds: 1),
      );
      addTearDown(cubit.close);

      await cubit.resendOtp(email: 'rina.kusuma@mail.id');

      verify(() => repository.forgotPassword(email: 'rina.kusuma@mail.id')).called(1);
      expect(cubit.state.showOtpSentBanner, isTrue);
      expect(cubit.state.ttlSeconds, 600);
      expect(cubit.state.resendCooldownSeconds, 60);

      // Calling again during active cooldown is ignored
      await cubit.resendOtp(email: 'rina.kusuma@mail.id');
      verifyNever(() => repository.forgotPassword(email: 'rina.kusuma@mail.id'));
    });

    blocTest<ResetPasswordCubit, ResetPasswordState>(
      'submit emits submitting then success on valid OTP',
      build: () {
        when(
          () => repository.resetPassword(
            email: 'rina.kusuma@mail.id',
            otp: '482910',
            newPassword: 'SandiBaru#2026',
          ),
        ).thenAnswer((_) async => const ApiSuccess<void>(null));
        return ResetPasswordCubit(repository, otpJustSent: false);
      },
      act: (cubit) => cubit.submit(
        email: 'rina.kusuma@mail.id',
        otp: '482910',
        newPassword: 'SandiBaru#2026',
      ),
      expect: () => [
        const ResetPasswordState(status: ResetPasswordStatus.submitting),
        const ResetPasswordState(status: ResetPasswordStatus.success),
      ],
    );

    blocTest<ResetPasswordCubit, ResetPasswordState>(
      'submit emits failure preserving 422 OTP fieldError',
      build: () {
        when(
          () => repository.resetPassword(
            email: 'rina.kusuma@mail.id',
            otp: '000000',
            newPassword: 'SandiBaru#2026',
          ),
        ).thenAnswer(
          (_) async => const ApiError<void>(
            ValidationFailure(
              message: 'Kode OTP tidak valid atau sudah kedaluwarsa.',
              fieldErrors: {'otp': 'Kode OTP salah.'},
            ),
          ),
        );
        return ResetPasswordCubit(repository, otpJustSent: false);
      },
      act: (cubit) => cubit.submit(
        email: 'rina.kusuma@mail.id',
        otp: '000000',
        newPassword: 'SandiBaru#2026',
      ),
      expect: () => const [
        ResetPasswordState(status: ResetPasswordStatus.submitting),
        ResetPasswordState(
          status: ResetPasswordStatus.failure,
          failure: ValidationFailure(
            message: 'Kode OTP tidak valid atau sudah kedaluwarsa.',
            fieldErrors: {'otp': 'Kode OTP salah.'},
          ),
        ),
      ],
    );
  });
}
