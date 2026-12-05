import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_state.dart';

import '../fixtures/auth_responses.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;
  final sampleUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

  setUp(() {
    repository = _MockAuthRepository();
  });

  group('RegisterCubit (3 Fields — Tanpa No WA)', () {
    blocTest<RegisterCubit, RegisterState>(
      'emits [Loading, Success] sending trimmed name & email without phone',
      build: () {
        when(
          () => repository.register(
            name: 'Dewi Anggrek',
            email: 'dewi.anggrek@example.com',
            password: 'MekarIndah#2026',
          ),
        ).thenAnswer((_) async => ApiSuccess<AuthUser>(sampleUser));
        return RegisterCubit(repository);
      },
      act: (cubit) => cubit.submit(
        name: '  Dewi Anggrek  ',
        email: '  dewi.anggrek@example.com  ',
        password: 'MekarIndah#2026',
      ),
      expect: () => [
        const RegisterLoading(),
        RegisterSuccess(sampleUser),
      ],
    );

    blocTest<RegisterCubit, RegisterState>(
      'emits [Loading, Failure] on 422 duplicate email',
      build: () {
        when(
          () => repository.register(
            name: 'Dewi Anggrek',
            email: 'dewi.anggrek@example.com',
            password: 'MekarIndah#2026',
          ),
        ).thenAnswer(
          (_) async => const ApiError<AuthUser>(
            ValidationFailure(
              message: 'Permintaan tidak valid.',
              fieldErrors: {'email': 'Email sudah terdaftar.'},
            ),
          ),
        );
        return RegisterCubit(repository);
      },
      act: (cubit) => cubit.submit(
        name: 'Dewi Anggrek',
        email: 'dewi.anggrek@example.com',
        password: 'MekarIndah#2026',
      ),
      expect: () => const [
        RegisterLoading(),
        RegisterFailure(
          ValidationFailure(
            message: 'Permintaan tidak valid.',
            fieldErrors: {'email': 'Email sudah terdaftar.'},
          ),
        ),
      ],
    );

    test('blocks duplicate submit while Loading', () async {
      final completer = Completer<ApiResult<AuthUser>>();
      when(
        () => repository.register(
          name: 'Dewi',
          email: 'dewi@mail.id',
          password: 'Password123',
        ),
      ).thenAnswer((_) => completer.future);

      final cubit = RegisterCubit(repository);
      addTearDown(cubit.close);

      final f1 = cubit.submit(name: 'Dewi', email: 'dewi@mail.id', password: 'Password123');
      final f2 = cubit.submit(name: 'Dewi', email: 'dewi@mail.id', password: 'Password123');

      completer.complete(ApiSuccess<AuthUser>(sampleUser));
      await Future.wait([f1, f2]);

      verify(
        () => repository.register(
          name: 'Dewi',
          email: 'dewi@mail.id',
          password: 'Password123',
        ),
      ).called(1);
    });
  });
}
