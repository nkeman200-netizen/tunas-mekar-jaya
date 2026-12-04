import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tunas_mekar_jaya/core/router/app_router.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';

class TunasMekarJayaApp extends StatefulWidget {
  const TunasMekarJayaApp({
    required this.healthRepository,
    super.key,
  });

  final HealthRepository healthRepository;

  @override
  State<TunasMekarJayaApp> createState() => _TunasMekarJayaAppState();
}

class _TunasMekarJayaAppState extends State<TunasMekarJayaApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouter.create(widget.healthRepository);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Tunas Mekar Jaya',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: _router,
    );
  }
}
