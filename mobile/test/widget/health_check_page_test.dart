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

class _MockHealthCheckCubit extends MockCubit<HealthCheckState>
    implements HealthCheckCubit {}

void main() {
  late _MockHealthCheckCubit cubit;

  setUp(() {
    cubit = _MockHealthCheckCubit();
    when(() => cubit.checkHealth()).thenAnswer((_) async {});
  });

  Widget buildTestWidget(HealthCheckState state) {
    whenListen(
      cubit,
      Stream<HealthCheckState>.fromIterable([state]),
      initialState: state,
    );

    return MaterialApp(
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: BlocProvider<HealthCheckCubit>.value(
        value: cubit,
        child: const HealthCheckPage(),
      ),
    );
  }

  group('HealthCheckPage Widget Tests (5 Wajib States)', () {
    testWidgets('renders Initial state with manual trigger button', (tester) async {
      await tester.pumpWidget(buildTestWidget(const HealthCheckInitial()));

      expect(find.textContaining('Belum memeriksa koneksi server'), findsOneWidget);
      final button = find.widgetWithText(ElevatedButton, 'Periksa Koneksi');
      expect(button, findsOneWidget);

      await tester.tap(button);
      verify(() => cubit.checkHealth()).called(1);
    });

    testWidgets('renders Loading state with disabled button (double-submit lock)', (tester) async {
      await tester.pumpWidget(buildTestWidget(const HealthCheckLoading()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final buttonWidget = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(buttonWidget.onPressed, isNull);
    });

    testWidgets('renders Success state showing API service metadata', (tester) async {
      const status = HealthStatus(
        service: 'tunas-mekar-jaya-api',
        version: '1.0.0',
        timestamp: '2026-12-01T09:00:00+07:00',
      );

      await tester.pumpWidget(buildTestWidget(const HealthCheckSuccess(status)));

      expect(find.text('Terhubung'), findsOneWidget);
      expect(find.text('tunas-mekar-jaya-api'), findsOneWidget);
      expect(find.text('1.0.0'), findsOneWidget);
      expect(find.text('2026-12-01T09:00:00+07:00'), findsOneWidget);
    });

    testWidgets('renders Failure state with retry button calling checkHealth', (tester) async {
      const failure = NetworkFailure(message: 'Server tidak merespons.');

      await tester.pumpWidget(buildTestWidget(const HealthCheckFailure(failure)));

      expect(find.text('Gagal Terhubung'), findsOneWidget);
      expect(find.text('Server tidak merespons.'), findsOneWidget);

      final retryButton = find.widgetWithText(ElevatedButton, 'Coba Lagi');
      expect(retryButton, findsOneWidget);

      await tester.tap(retryButton);
      verify(() => cubit.checkHealth()).called(1);
    });
  });
}
