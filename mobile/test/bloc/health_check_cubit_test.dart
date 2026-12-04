import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_state.dart';

class _MockHealthRepository extends Mock implements HealthRepository {}

void main() {
  late _MockHealthRepository repository;

  const sampleStatus = HealthStatus(
    service: 'tunas-mekar-jaya-api',
    version: '1.0.0',
    timestamp: '2026-12-01T09:00:00+07:00',
  );

  setUp(() {
    repository = _MockHealthRepository();
  });

  group('HealthCheckCubit', () {
    test('initial state is HealthCheckInitial', () {
      final cubit = HealthCheckCubit(repository);
      expect(cubit.state, const HealthCheckInitial());
      addTearDown(cubit.close);
    });

    blocTest<HealthCheckCubit, HealthCheckState>(
      'emits [Loading, Success] when repository returns ApiSuccess',
      build: () {
        when(() => repository.getHealth()).thenAnswer(
          (_) async => const ApiSuccess<HealthStatus>(sampleStatus),
        );
        return HealthCheckCubit(repository);
      },
      act: (cubit) => cubit.checkHealth(),
      expect: () => const [
        HealthCheckLoading(),
        HealthCheckSuccess(sampleStatus),
      ],
      verify: (_) {
        verify(() => repository.getHealth()).called(1);
      },
    );

    blocTest<HealthCheckCubit, HealthCheckState>(
      'emits [Loading, Failure] when repository returns ApiError',
      build: () {
        when(() => repository.getHealth()).thenAnswer(
          (_) async => const ApiError<HealthStatus>(
            NetworkFailure(message: 'Tidak dapat terhubung ke server.'),
          ),
        );
        return HealthCheckCubit(repository);
      },
      act: (cubit) => cubit.checkHealth(),
      expect: () => const [
        HealthCheckLoading(),
        HealthCheckFailure(
          NetworkFailure(message: 'Tidak dapat terhubung ke server.'),
        ),
      ],
    );

    test('ignores duplicate checkHealth call while Loading (double-submit guard)', () async {
      final completer = Completer<ApiResult<HealthStatus>>();
      when(() => repository.getHealth()).thenAnswer((_) => completer.future);

      final cubit = HealthCheckCubit(repository);
      addTearDown(cubit.close);

      final firstCall = cubit.checkHealth();
      final secondCall = cubit.checkHealth();

      expect(cubit.state, const HealthCheckLoading());
      completer.complete(const ApiSuccess<HealthStatus>(sampleStatus));

      await Future.wait([firstCall, secondCall]);

      verify(() => repository.getHealth()).called(1);
      expect(cubit.state, const HealthCheckSuccess(sampleStatus));
    });

    test('does not throw StateError if closed before async response finishes', () async {
      final completer = Completer<ApiResult<HealthStatus>>();
      when(() => repository.getHealth()).thenAnswer((_) => completer.future);

      final cubit = HealthCheckCubit(repository);
      final call = cubit.checkHealth();

      await cubit.close();
      completer.complete(const ApiSuccess<HealthStatus>(sampleStatus));

      await expectLater(call, completes);
    });
  });
}
