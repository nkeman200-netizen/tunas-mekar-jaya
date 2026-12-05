import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_state.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;

  setUp(() {
    repository = _MockAuthRepository();
  });

  group('ChangePasswordCubit (4A)', () {
    blocTest<ChangePasswordCubit, ChangePasswordState>(
      'emits [Loading, Success] when password update succeeds',
      build: () {
        when(
          () => repository.changePassword(
            currentPassword: 'MekarIndah#2026',
            newPassword: 'SandiBaru#2026',
          ),
        ).thenAnswer((_) async => const ApiSuccess<void>(null));
        return ChangePasswordCubit(repository);
      },
      act: (cubit) => cubit.submit(
        currentPassword: 'MekarIndah#2026',
        newPassword: 'SandiBaru#2026',
      ),
      expect: () => const [
        ChangePasswordLoading(),
        ChangePasswordSuccess(),
      ],
    );

    blocTest<ChangePasswordCubit, ChangePasswordState>(
      'emits [Loading, Failure] with 422 current_password field error',
      build: () {
        when(
          () => repository.changePassword(
            currentPassword: 'salah',
            newPassword: 'SandiBaru#2026',
          ),
        ).thenAnswer(
          (_) async => const ApiError<void>(
            ValidationFailure(
              message: 'Kata sandi saat ini tidak sesuai.',
              fieldErrors: {'current_password': 'Kata sandi saat ini salah.'},
            ),
          ),
        );
        return ChangePasswordCubit(repository);
      },
      act: (cubit) => cubit.submit(
        currentPassword: 'salah',
        newPassword: 'SandiBaru#2026',
      ),
      expect: () => const [
        ChangePasswordLoading(),
        ChangePasswordFailure(
          ValidationFailure(
            message: 'Kata sandi saat ini tidak sesuai.',
            fieldErrors: {'current_password': 'Kata sandi saat ini salah.'},
          ),
        ),
      ],
    );
  });
}
