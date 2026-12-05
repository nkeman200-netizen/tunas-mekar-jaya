import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_state.dart';

import '../fixtures/auth_responses.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;
  final sampleUser = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

  setUp(() {
    repository = _MockAuthRepository();
  });

  group('LoginCubit', () {
    test('initial state is LoginInitial', () {
      final cubit = LoginCubit(repository);
      addTearDown(cubit.close);
      expect(cubit.state, const LoginInitial());
    });

    blocTest<LoginCubit, LoginState>(
      'emits [Loading, Success] on valid credentials',
      build: () {
        when(
          () => repository.login(
            email: 'dewi.anggrek@example.com',
            password: 'MekarIndah#2026',
          ),
        ).thenAnswer((_) async => ApiSuccess<AuthUser>(sampleUser));
        return LoginCubit(repository);
      },
      act: (cubit) => cubit.submit(
        email: '  dewi.anggrek@example.com  ',
        password: 'MekarIndah#2026',
      ),
      expect: () => [
        const LoginLoading(),
        LoginSuccess(sampleUser),
      ],
    );

    blocTest<LoginCubit, LoginState>(
      'emits [Loading, Failure] preserving 422 fieldErrors',
      build: () {
        when(
          () => repository.login(
            email: 'bad@mail',
            password: 'secret',
          ),
        ).thenAnswer(
          (_) async => const ApiError<AuthUser>(
            ValidationFailure(
              message: 'Permintaan tidak valid.',
              fieldErrors: {'email': 'Format email tidak valid.'},
            ),
          ),
        );
        return LoginCubit(repository);
      },
      act: (cubit) => cubit.submit(email: 'bad@mail', password: 'secret'),
      expect: () => const [
        LoginLoading(),
        LoginFailure(
          ValidationFailure(
            message: 'Permintaan tidak valid.',
            fieldErrors: {'email': 'Format email tidak valid.'},
          ),
        ),
      ],
    );

    test('ignores duplicate submit while Loading (double-submit lock)', () async {
      final completer = Completer<ApiResult<AuthUser>>();
      when(() => repository.login(email: 'a@b.id', password: 'secret'))
          .thenAnswer((_) => completer.future);

      final cubit = LoginCubit(repository);
      addTearDown(cubit.close);

      final f1 = cubit.submit(email: 'a@b.id', password: 'secret');
      final f2 = cubit.submit(email: 'a@b.id', password: 'secret');

      expect(cubit.state, const LoginLoading());
      completer.complete(ApiSuccess<AuthUser>(sampleUser));
      await Future.wait([f1, f2]);

      verify(() => repository.login(email: 'a@b.id', password: 'secret')).called(1);
    });
  });
}
