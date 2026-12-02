import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/pages/health_check_page.dart';

class AppRouter {
  const AppRouter._();

  static GoRouter create(HealthRepository healthRepository) {
    return GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          name: 'health_check',
          builder: (context, state) => BlocProvider<HealthCheckCubit>(
            create: (_) => HealthCheckCubit(healthRepository),
            child: const HealthCheckPage(),
          ),
        ),
      ],
    );
  }
}
