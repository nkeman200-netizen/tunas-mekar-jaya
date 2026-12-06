import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final deps = AppAuthDependencies.create();

  runApp(
    TunasMekarJayaApp(
      healthRepository: deps.healthRepository,
      authRepository: deps.authRepository,
      adminOpsRepository: deps.adminOpsRepository,
      storefrontRepository: deps.storefrontRepository,
      tokenStorage: deps.tokenStorage,
      sessionExpiryNotifier: deps.sessionExpiryNotifier,
      authSessionCubit: deps.authSessionCubit,
      adminCatalogRepository: deps.adminCatalogRepository,
    ),
  );
}
