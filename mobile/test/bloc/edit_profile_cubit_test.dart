import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_state.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  late _MockProfileRepository mockRepo;

  const updatedUser = AuthUser(
    id: 15,
    name: 'Dewi Baru',
    email: 'dewi@example.com',
    phone: null,
    role: AuthUserRole.customer,
    isActive: true,
    createdAt: '2026-12-04T10:00:00+07:00',
  );

  setUp(() {
    mockRepo = _MockProfileRepository();
  });

  group('EditProfileCubit', () {
    blocTest<EditProfileCubit, EditProfileState>(
      'emits [Loading, Success] saat updateProfile berhasil',
      build: () {
        when(() => mockRepo.updateProfile(name: 'Dewi Baru', phone: null))
            .thenAnswer((_) async => const ApiSuccess(updatedUser));
        return EditProfileCubit(mockRepo);
      },
      act: (cubit) => cubit.submit(name: '  Dewi Baru ', phone: '   '),
      expect: () => [
        const EditProfileLoading(),
        const EditProfileSuccess(updatedUser),
      ],
    );

    blocTest<EditProfileCubit, EditProfileState>(
      'emits [Loading, Failure] dengan fieldErrors 422 saat validasi server gagal',
      build: () {
        when(() => mockRepo.updateProfile(name: 'Dewi', phone: '123'))
            .thenAnswer(
          (_) async => const ApiError(
            ValidationFailure(
              message: 'Input tidak valid',
              fieldErrors: {'phone': 'Nomor telepon minimal 8 digit.'},
            ),
          ),
        );
        return EditProfileCubit(mockRepo);
      },
      act: (cubit) => cubit.submit(name: 'Dewi', phone: '123'),
      expect: () => [
        const EditProfileLoading(),
        const EditProfileFailure(
          ValidationFailure(
            message: 'Input tidak valid',
            fieldErrors: {'phone': 'Nomor telepon minimal 8 digit.'},
          ),
        ),
      ],
    );
  });
}
