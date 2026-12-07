import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/firebase_push_token_provider.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_token_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final firebaseReady = await initializeFirebaseSafely();
  final pushClient = firebaseReady ? FirebaseMessagingClientImpl() : null;
  final PushTokenProvider pushProvider = pushClient != null
      ? FirebasePushTokenProvider(client: pushClient)
      : const NoopPushTokenProvider();

  final deps = AppAuthDependencies.create(
    pushTokenProvider: pushProvider,
    pushMessagingClient: pushClient,
  );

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
      pushMessagingClient: deps.pushMessagingClient,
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
