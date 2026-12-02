import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_state.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/pages/health_check_page.dart';

import '../helpers/golden_test_helper.dart';

class _MockHealthCheckCubit extends MockCubit<HealthCheckState>
    implements HealthCheckCubit {}

void main() {
  late _MockHealthCheckCubit cubit;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFontsForGolden();
  });

  setUp(() {
    cubit = _MockHealthCheckCubit();
    when(() => cubit.checkHealth()).thenAnswer((_) async {});
  });

  Widget buildGoldenApp(HealthCheckState state) {
    whenListen(
      cubit,
      Stream<HealthCheckState>.fromIterable([state]),
      initialState: state,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: BlocProvider<HealthCheckCubit>.value(
        value: cubit,
        child: const HealthCheckPage(),
      ),
    );
  }

  group('HealthCheckPage Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: Initial state', (tester) async {
      configureGoldenViewport(tester);

      await tester.pumpWidget(buildGoldenApp(const HealthCheckInitial()));
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/health_check_initial.png'),
      );
    });

    testWidgets('golden: Loading state (disabled CTA)', (tester) async {
      configureGoldenViewport(tester);

      await tester.pumpWidget(buildGoldenApp(const HealthCheckLoading()));
      await tester.pump(const Duration(milliseconds: 300));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/health_check_loading.png'),
      );
    });

    testWidgets('golden: Success state (connected metadata)', (tester) async {
      configureGoldenViewport(tester);

      const status = HealthStatus(
        service: 'tunas-mekar-jaya-api',
        version: '1.0.0',
        timestamp: '2026-12-01T09:00:00+07:00',
      );

      await tester.pumpWidget(buildGoldenApp(const HealthCheckSuccess(status)));
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/health_check_success.png'),
      );
    });

    testWidgets('golden: Failure state (error card + retry CTA)', (tester) async {
      configureGoldenViewport(tester);

      const failure = NetworkFailure(
        message: 'Tidak dapat terhubung ke server. Pastikan koneksi internet aktif.',
      );

      await tester.pumpWidget(buildGoldenApp(const HealthCheckFailure(failure)));
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/health_check_failure.png'),
      );
    });
  });
}
