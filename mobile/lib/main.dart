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
      cartCheckoutRepository: deps.cartCheckoutRepository,
      paymentRepository: deps.paymentRepository,
      ordersRepository: deps.ordersRepository,
      notificationsRepository: deps.notificationsRepository,
      reviewsRepository: deps.reviewsRepository,
      vouchersRepository: deps.vouchersRepository,
      adminReportsRepository: deps.adminReportsRepository,
      pushTokenProvider: deps.pushTokenProvider,
      deviceTokenSyncCoordinator: deps.deviceTokenSyncCoordinator,
      tokenStorage: deps.tokenStorage,
      sessionExpiryNotifier: deps.sessionExpiryNotifier,
      authSessionCubit: deps.authSessionCubit,
      profileRepository: deps.profileRepository,
      addressRepository: deps.addressRepository,
      helpRepository: deps.helpRepository,
      adminCatalogRepository: deps.adminCatalogRepository,
    ),
  );
}
