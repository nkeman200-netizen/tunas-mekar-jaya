import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tunas_mekar_jaya/core/network/auth_interceptor.dart';
import 'package:tunas_mekar_jaya/core/network/dio_client.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/router/app_router.dart';
import 'package:tunas_mekar_jaya/core/router/go_router_refresh_stream.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/address_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/address_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_catalog_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_catalog_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/device_product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/data/admin_ops_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/data/admin_ops_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/data/admin_reports_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/data/health_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/help/data/help_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/help/data/help_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/help/data/platform_url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/device_token_sync_coordinator.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/firebase_push_token_provider.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_messaging_client.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/push_token_provider.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/data/payment_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/payment/data/payment_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_snap_page.dart';
import 'package:tunas_mekar_jaya/features/profile/data/profile_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/profile/data/profile_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/device_review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';

/// Wadah DI terpusat untuk `main.dart` & fallback internal `TunasMekarJayaApp`.
class AppAuthDependencies {
  AppAuthDependencies._({
    required this.dioClient,
    required this.refreshDio,
    required this.tokenStorage,
    required this.sessionExpiryNotifier,
    required this.authRepository,
    required this.healthRepository,
    required this.profileRepository,
    required this.addressRepository,
    required this.helpRepository,
    required this.adminCatalogRepository,
    required this.adminOpsRepository,
    required this.storefrontRepository,
    required this.cartCheckoutRepository,
    required this.paymentRepository,
    required this.ordersRepository,
    required this.notificationsRepository,
    required this.reviewsRepository,
    required this.vouchersRepository,
    required this.adminReportsRepository,
    required this.pushTokenProvider,
    required this.pushMessagingClient,
    required this.deviceTokenSyncCoordinator,
    required this.authSessionCubit,
  });

  final DioClient dioClient;
  final Dio refreshDio;
  final TokenStorage tokenStorage;
  final SessionExpiryNotifier sessionExpiryNotifier;
  final AuthRepository authRepository;
  final HealthRepository healthRepository;
  final ProfileRepository profileRepository;
  final AddressRepository addressRepository;
  final HelpRepository helpRepository;
  final AdminCatalogRepository adminCatalogRepository;
  final AdminOpsRepository adminOpsRepository;
  final StorefrontRepository storefrontRepository;
  final CartCheckoutRepository cartCheckoutRepository;
  final PaymentRepository paymentRepository;
  final OrdersRepository ordersRepository;
  final NotificationsRepository notificationsRepository;
  final ReviewsRepository reviewsRepository;
  final VouchersRepository vouchersRepository;
  final AdminReportsRepository adminReportsRepository;
  final PushTokenProvider pushTokenProvider;
  final PushMessagingClient? pushMessagingClient;
  final DeviceTokenSyncCoordinator deviceTokenSyncCoordinator;
  final AuthSessionCubit authSessionCubit;

  static ({DioClient dioClient, Dio refreshDio}) createAuthenticatedDio({
    required TokenStorage tokenStorage,
    required SessionExpiryNotifier sessionExpiryNotifier,
    required bool Function() shouldAttachAuth,
  }) {
    final dioClient = DioClient();
    final refreshDio = dioClient.createRefreshDio();
    dioClient.dio.interceptors.add(
      AuthInterceptor(
        dio: dioClient.dio,
        refreshDio: refreshDio,
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: sessionExpiryNotifier,
        shouldAttachAuth: shouldAttachAuth,
      ),
    );
    return (dioClient: dioClient, refreshDio: refreshDio);
  }

  factory AppAuthDependencies.create({
    TokenStorage? tokenStorage,
    SessionExpiryNotifier? sessionExpiryNotifier,
    AuthSessionCubit? authSessionCubit,
    HealthRepository? healthRepository,
    PushTokenProvider? pushTokenProvider,
    PushMessagingClient? pushMessagingClient,
    Duration minSplashDuration = const Duration(milliseconds: 1200),
  }) {
    final resolvedStorage = tokenStorage ?? SecureTokenStorage();
    final resolvedNotifier =
        sessionExpiryNotifier ?? SessionExpiryNotifier();
    AuthSessionCubit? cubitHolder = authSessionCubit;
    final network = createAuthenticatedDio(
      tokenStorage: resolvedStorage,
      sessionExpiryNotifier: resolvedNotifier,
      shouldAttachAuth: () => cubitHolder?.shouldAttachAuth ?? true,
    );
    final dioClient = network.dioClient;
    final refreshDio = network.refreshDio;

    final authRepo = AuthRepositoryImpl(
      remoteDataSource: AuthRemoteDataSource(
        dio: dioClient.dio,
        refreshDio: refreshDio,
      ),
      tokenStorage: resolvedStorage,
    );
    Future<void> Function()? beforeLogoutCallback;
    final resolvedCubit = authSessionCubit ??
        AuthSessionCubit(
          repository: authRepo,
          tokenStorage: resolvedStorage,
          sessionExpiryNotifier: resolvedNotifier,
          onBeforeLogout: () async => await beforeLogoutCallback?.call(),
          minSplashDuration: minSplashDuration,
        );
    cubitHolder = resolvedCubit;

    final notificationsRepo = NotificationsRepositoryImpl(
      NotificationsRemoteDatasource(dioClient.dio),
    );
    final resolvedPushTokenProvider =
        pushTokenProvider ?? const NoopPushTokenProvider();
    final deviceTokenSyncCoordinator = DeviceTokenSyncCoordinator(
      repository: notificationsRepo,
      tokenProvider: resolvedPushTokenProvider,
    );
    beforeLogoutCallback = deviceTokenSyncCoordinator.deactivateBeforeLogout;

    return AppAuthDependencies._(
      dioClient: dioClient,
      refreshDio: refreshDio,
      tokenStorage: resolvedStorage,
      sessionExpiryNotifier: resolvedNotifier,
      authRepository: authRepo,
      healthRepository: healthRepository ?? HealthRepositoryImpl(dioClient.dio),
      profileRepository: ProfileRepositoryImpl(
        ProfileRemoteDataSource(dioClient.dio),
      ),
      addressRepository: AddressRepositoryImpl(
        AddressRemoteDataSource(dioClient.dio),
      ),
      helpRepository: HelpRepositoryImpl(
        HelpRemoteDataSource(dioClient.dio),
      ),
      adminCatalogRepository: AdminCatalogRepositoryImpl(
        AdminCatalogRemoteDataSource(dioClient.dio),
      ),
      adminOpsRepository: AdminOpsRepositoryImpl(
        AdminOpsRemoteDatasource(dioClient.dio),
      ),
      storefrontRepository: StorefrontRepositoryImpl(
        StorefrontRemoteDatasource(dioClient.dio),
      ),
      cartCheckoutRepository: CartCheckoutRepositoryImpl(
        CartCheckoutRemoteDatasource(dioClient.dio),
      ),
      paymentRepository: PaymentRepositoryImpl(
        PaymentRemoteDatasource(dioClient.dio),
      ),
      ordersRepository: OrdersRepositoryImpl(
        OrdersRemoteDatasource(dioClient.dio),
      ),
      notificationsRepository: notificationsRepo,
      reviewsRepository: ReviewsRepositoryImpl(
        ReviewsRemoteDatasource(dioClient.dio),
      ),
      vouchersRepository: VouchersRepositoryImpl(
        VouchersRemoteDatasource(dioClient.dio),
      ),
      adminReportsRepository: AdminReportsRepositoryImpl(
        AdminReportsRemoteDatasource(dioClient.dio),
      ),
      pushTokenProvider: resolvedPushTokenProvider,
      pushMessagingClient: pushMessagingClient,
      deviceTokenSyncCoordinator: deviceTokenSyncCoordinator,
      authSessionCubit: resolvedCubit,
    );
  }

  Future<void> dispose({
    required bool closeSessionCubit,
    required bool disposeNotifier,
  }) async {
    await deviceTokenSyncCoordinator.dispose();
    dioClient.dio.close();
    refreshDio.close();
    if (closeSessionCubit) {
      await authSessionCubit.close();
    }
    if (disposeNotifier) {
      await sessionExpiryNotifier.dispose();
    }
  }
}

/// Root aplikasi Flutter terkunci Light Mode dengan DI & global session listener.
class TunasMekarJayaApp extends StatefulWidget {
  const TunasMekarJayaApp({
    required this.healthRepository,
    this.authRepository,
    this.adminOpsRepository,
    this.storefrontRepository,
    this.cartCheckoutRepository,
    this.paymentRepository,
    this.ordersRepository,
    this.notificationsRepository,
    this.reviewsRepository,
    this.reviewPhotoPickerService,
    this.vouchersRepository,
    this.adminReportsRepository,
    this.pushTokenProvider,
    this.pushMessagingClient,
    this.deviceTokenSyncCoordinator,
    this.snapWebViewBuilder,
    this.tokenStorage,
    this.sessionExpiryNotifier,
    this.authSessionCubit,
    this.profileRepository,
    this.addressRepository,
    this.helpRepository,
    this.urlLauncherService,
    this.adminCatalogRepository,
    this.productImagePickerService,
    this.minSplashDuration = const Duration(milliseconds: 1200),
    this.initialLocation,
    super.key,
  });

  final HealthRepository healthRepository;
  final AuthRepository? authRepository;
  final AdminOpsRepository? adminOpsRepository;
  final StorefrontRepository? storefrontRepository;
  final CartCheckoutRepository? cartCheckoutRepository;
  final PaymentRepository? paymentRepository;
  final OrdersRepository? ordersRepository;
  final NotificationsRepository? notificationsRepository;
  final ReviewsRepository? reviewsRepository;
  final ReviewPhotoPickerService? reviewPhotoPickerService;
  final VouchersRepository? vouchersRepository;
  final AdminReportsRepository? adminReportsRepository;
  final PushTokenProvider? pushTokenProvider;
  final PushMessagingClient? pushMessagingClient;
  final DeviceTokenSyncCoordinator? deviceTokenSyncCoordinator;
  final SnapWebViewWidgetBuilder? snapWebViewBuilder;
  final TokenStorage? tokenStorage;
  final SessionExpiryNotifier? sessionExpiryNotifier;
  final AuthSessionCubit? authSessionCubit;
  final ProfileRepository? profileRepository;
  final AddressRepository? addressRepository;
  final HelpRepository? helpRepository;
  final UrlLauncherService? urlLauncherService;
  final AdminCatalogRepository? adminCatalogRepository;
  final ProductImagePickerService? productImagePickerService;
  final Duration minSplashDuration;
  final String? initialLocation;

  @override
  State<TunasMekarJayaApp> createState() => _TunasMekarJayaAppState();
}

class _TunasMekarJayaAppState extends State<TunasMekarJayaApp>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  AppAuthDependencies? _ownedDependencies;
  DioClient? _ownedFallbackDioClient;
  Dio? _ownedFallbackRefreshDio;
  SessionExpiryNotifier? _ownedExpiryNotifier;
  AuthSessionCubit? _ownedSessionCubit;
  DeviceTokenSyncCoordinator? _ownedDeviceTokenCoordinator;
  late final AuthRepository _authRepository;
  late final AdminOpsRepository? _adminOpsRepository;
  late final StorefrontRepository? _storefrontRepository;
  late final CartCheckoutRepository? _cartCheckoutRepository;
  late final PaymentRepository? _paymentRepository;
  late final OrdersRepository? _ordersRepository;
  late final NotificationsRepository? _notificationsRepository;
  late final ReviewsRepository? _reviewsRepository;
  late final ReviewPhotoPickerService _reviewPhotoPickerService;
  late final VouchersRepository? _vouchersRepository;
  late final AdminReportsRepository? _adminReportsRepository;
  DeviceTokenSyncCoordinator? _deviceTokenSyncCoordinator;
  UnreadNotificationsCubit? _unreadNotificationsCubit;
  StreamSubscription<IncomingPushMessage>? _fgPushSub;
  StreamSubscription<IncomingPushMessage>? _openedPushSub;
  IncomingPushMessage? _pendingInitialPush;
  int? _lastSyncedSessionUserId;
  final ValueNotifier<int> _customerOrdersRefreshSignal = ValueNotifier<int>(0);
  final ValueNotifier<int> _adminOrdersRefreshSignal = ValueNotifier<int>(0);
  CartCubit? _cartCubit;
  late final AuthSessionCubit _sessionCubit;
  late final ProfileRepository _profileRepository;
  late final AddressRepository _addressRepository;
  late final HelpRepository _helpRepository;
  late final UrlLauncherService _urlLauncherService;
  late final AdminCatalogRepository _adminCatalogRepository;
  late final ProductImagePickerService _imagePickerService;
  late final GoRouterRefreshStream _refreshStream;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _urlLauncherService =
        widget.urlLauncherService ?? const PlatformUrlLauncherService();
    _imagePickerService =
        widget.productImagePickerService ?? DeviceProductImagePickerService();
    _reviewPhotoPickerService =
        widget.reviewPhotoPickerService ?? DeviceReviewPhotoPickerService();

    if (widget.authRepository == null) {
      final deps = AppAuthDependencies.create(
        tokenStorage: widget.tokenStorage,
        sessionExpiryNotifier: widget.sessionExpiryNotifier,
        authSessionCubit: widget.authSessionCubit,
        healthRepository: widget.healthRepository,
        minSplashDuration: widget.minSplashDuration,
      );
      _ownedDependencies = deps;
      _authRepository = deps.authRepository;
      _adminOpsRepository = widget.adminOpsRepository ?? deps.adminOpsRepository;
      _storefrontRepository =
          widget.storefrontRepository ?? deps.storefrontRepository;
      _cartCheckoutRepository =
          widget.cartCheckoutRepository ?? deps.cartCheckoutRepository;
      _paymentRepository = widget.paymentRepository ?? deps.paymentRepository;
      _ordersRepository = widget.ordersRepository ?? deps.ordersRepository;
      _notificationsRepository =
          widget.notificationsRepository ?? deps.notificationsRepository;
      _reviewsRepository = widget.reviewsRepository ?? deps.reviewsRepository;
      _vouchersRepository = widget.vouchersRepository ?? deps.vouchersRepository;
      _adminReportsRepository =
          widget.adminReportsRepository ?? deps.adminReportsRepository;
      _deviceTokenSyncCoordinator =
          widget.deviceTokenSyncCoordinator ?? deps.deviceTokenSyncCoordinator;
      _sessionCubit = deps.authSessionCubit;
      _profileRepository = widget.profileRepository ?? deps.profileRepository;
      _addressRepository = widget.addressRepository ?? deps.addressRepository;
      _helpRepository = widget.helpRepository ?? deps.helpRepository;
      _adminCatalogRepository =
          widget.adminCatalogRepository ?? deps.adminCatalogRepository;
    } else {
      final tokenStorage = widget.tokenStorage ?? SecureTokenStorage();
      final expiryNotifier = widget.sessionExpiryNotifier ??
          (_ownedExpiryNotifier = SessionExpiryNotifier());
      _authRepository = widget.authRepository!;
      _adminOpsRepository = widget.adminOpsRepository;
      _storefrontRepository = widget.storefrontRepository;
      _cartCheckoutRepository = widget.cartCheckoutRepository;
      _paymentRepository = widget.paymentRepository;
      _ordersRepository = widget.ordersRepository;
      _notificationsRepository = widget.notificationsRepository;
      _reviewsRepository = widget.reviewsRepository;
      _vouchersRepository = widget.vouchersRepository;
      _adminReportsRepository = widget.adminReportsRepository;
      if (widget.deviceTokenSyncCoordinator != null) {
        _deviceTokenSyncCoordinator = widget.deviceTokenSyncCoordinator;
      } else if (_notificationsRepository != null) {
        _ownedDeviceTokenCoordinator = DeviceTokenSyncCoordinator(
          repository: _notificationsRepository,
          tokenProvider:
              widget.pushTokenProvider ?? const NoopPushTokenProvider(),
        );
        _deviceTokenSyncCoordinator = _ownedDeviceTokenCoordinator;
      }
      _sessionCubit = widget.authSessionCubit ??
          (_ownedSessionCubit = AuthSessionCubit(
            repository: _authRepository,
            tokenStorage: tokenStorage,
            sessionExpiryNotifier: expiryNotifier,
            onBeforeLogout: _deviceTokenSyncCoordinator?.deactivateBeforeLogout,
            minSplashDuration: widget.minSplashDuration,
          ));
      final needsFallbackDio = widget.profileRepository == null ||
          widget.addressRepository == null ||
          widget.helpRepository == null ||
          widget.adminCatalogRepository == null;
      Dio? fallbackDio;
      if (needsFallbackDio) {
        final fallbackNetwork = AppAuthDependencies.createAuthenticatedDio(
          tokenStorage: tokenStorage,
          sessionExpiryNotifier: expiryNotifier,
          shouldAttachAuth: () => _sessionCubit.shouldAttachAuth,
        );
        _ownedFallbackDioClient = fallbackNetwork.dioClient;
        _ownedFallbackRefreshDio = fallbackNetwork.refreshDio;
        fallbackDio = fallbackNetwork.dioClient.dio;
      }
      _profileRepository = widget.profileRepository ??
          ProfileRepositoryImpl(ProfileRemoteDataSource(fallbackDio!));
      _addressRepository = widget.addressRepository ??
          AddressRepositoryImpl(AddressRemoteDataSource(fallbackDio!));
      _helpRepository = widget.helpRepository ??
          HelpRepositoryImpl(HelpRemoteDataSource(fallbackDio!));
      _adminCatalogRepository = widget.adminCatalogRepository ??
          AdminCatalogRepositoryImpl(
            AdminCatalogRemoteDataSource(fallbackDio!),
          );
    }

    if (_cartCheckoutRepository != null) {
      _cartCubit = CartCubit(_cartCheckoutRepository);
    }
    if (_notificationsRepository != null) {
      _unreadNotificationsCubit =
          UnreadNotificationsCubit(_notificationsRepository);
    }

    _refreshStream = GoRouterRefreshStream(_sessionCubit.stream);
    _router = AppRouter.create(
      authSessionCubit: _sessionCubit,
      authRepository: _authRepository,
      healthRepository: widget.healthRepository,
      profileRepository: _profileRepository,
      addressRepository: _addressRepository,
      helpRepository: _helpRepository,
      urlLauncherService: _urlLauncherService,
      adminCatalogRepository: _adminCatalogRepository,
      productImagePickerService: _imagePickerService,
      adminOpsRepository: _adminOpsRepository,
      storefrontRepository: _storefrontRepository,
      cartCheckoutRepository: _cartCheckoutRepository,
      cartCubit: _cartCubit,
      paymentRepository: _paymentRepository,
      ordersRepository: _ordersRepository,
      notificationsRepository: _notificationsRepository,
      reviewsRepository: _reviewsRepository,
      reviewPhotoPickerService: _reviewPhotoPickerService,
      vouchersRepository: _vouchersRepository,
      adminReportsRepository: _adminReportsRepository,
      unreadNotificationsCubit: _unreadNotificationsCubit,
      customerOrdersRefreshSignal: _customerOrdersRefreshSignal,
      adminOrdersRefreshSignal: _adminOrdersRefreshSignal,
      snapWebViewBuilder: widget.snapWebViewBuilder,
      refreshListenable: _refreshStream,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      initialLocation: widget.initialLocation,
    );

    if (_sessionCubit.state is AuthSessionBootstrapping) {
      unawaited(_sessionCubit.bootstrap());
    } else {
      _syncCartWithSession(_sessionCubit.state);
      _syncNotificationsWithSession(_sessionCubit.state);
    }

    _attachPushMessageListeners();
  }

  void _attachPushMessageListeners() {
    final pushClient = widget.pushMessagingClient;
    if (pushClient == null) {
      return;
    }
    _fgPushSub = pushClient.onForegroundMessage.listen(_onForegroundPush);
    _openedPushSub = pushClient.onMessageOpenedApp.listen(_onOpenedPush);
    unawaited(
      pushClient.getInitialMessage().then((initialMsg) {
        if (initialMsg == null || !mounted) {
          return;
        }
        if (_sessionCubit.state is AuthSessionAuthenticated) {
          _onOpenedPush(initialMsg);
        } else {
          _pendingInitialPush = initialMsg;
        }
      }).catchError((_) {}),
    );
  }

  void _onForegroundPush(IncomingPushMessage message) {
    final session = _sessionCubit.state;
    if (session is! AuthSessionAuthenticated) {
      return;
    }
    if (_unreadNotificationsCubit != null) {
      unawaited(
        _unreadNotificationsCubit!.loadUnreadCount(userId: session.user.id),
      );
    }
    if (session.user.role == AuthUserRole.customer) {
      _customerOrdersRefreshSignal.value++;
    } else {
      _adminOrdersRefreshSignal.value++;
    }

    final text = message.displayText;
    if (text.isEmpty) {
      return;
    }
    final targetRoute = resolvePushMessageTargetRoute(
      role: session.user.role,
      message: message,
    );
    _scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(text),
        action: targetRoute == null
            ? null
            : SnackBarAction(
                label: 'Lihat',
                onPressed: () => _router.push(targetRoute),
              ),
      ),
    );
  }

  void _onOpenedPush(IncomingPushMessage message) {
    final session = _sessionCubit.state;
    if (session is! AuthSessionAuthenticated) {
      return;
    }
    if (_unreadNotificationsCubit != null) {
      unawaited(
        _unreadNotificationsCubit!.loadUnreadCount(userId: session.user.id),
      );
    }
    final targetRoute = resolvePushMessageTargetRoute(
      role: session.user.role,
      message: message,
    );
    if (targetRoute != null) {
      _router.push(targetRoute);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final session = _sessionCubit.state;
      final unreadCubit = _unreadNotificationsCubit;
      if (session is AuthSessionAuthenticated && unreadCubit != null) {
        unawaited(unreadCubit.refreshIfDue(userId: session.user.id));
      }
    }
  }

  void _syncCartWithSession(AuthSessionState state) {
    final cartCubit = _cartCubit;
    if (cartCubit == null) {
      return;
    }
    if (state is AuthSessionAuthenticated &&
        state.user.role == AuthUserRole.customer) {
      unawaited(cartCubit.loadCart());
    } else if (state is AuthSessionGuest || state is AuthSessionAuthenticated) {
      cartCubit.reset();
    }
  }

  void _syncNotificationsWithSession(AuthSessionState state) {
    final unreadCubit = _unreadNotificationsCubit;
    final tokenCoordinator = _deviceTokenSyncCoordinator;
    if (state is AuthSessionAuthenticated) {
      final userId = state.user.id;
      if (_lastSyncedSessionUserId != userId) {
        _lastSyncedSessionUserId = userId;
        if (unreadCubit != null) {
          unawaited(unreadCubit.loadUnreadCount(userId: userId));
        }
        if (tokenCoordinator != null) {
          unawaited(tokenCoordinator.syncForUser(userId: userId));
        }
      }
      final pendingPush = _pendingInitialPush;
      if (pendingPush != null) {
        _pendingInitialPush = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _onOpenedPush(pendingPush);
          }
        });
      }
    } else if (state is AuthSessionGuest) {
      _lastSyncedSessionUserId = null;
      unreadCubit?.reset();
      tokenCoordinator?.clearSessionTracking();
    }
  }

  @override
  void dispose() {
    unawaited(_fgPushSub?.cancel());
    unawaited(_openedPushSub?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    _refreshStream.dispose();
    _customerOrdersRefreshSignal.dispose();
    _adminOrdersRefreshSignal.dispose();
    if (_cartCubit != null) {
      unawaited(_cartCubit!.close());
    }
    if (_unreadNotificationsCubit != null) {
      unawaited(_unreadNotificationsCubit!.close());
    }
    if (_ownedDeviceTokenCoordinator != null) {
      unawaited(_ownedDeviceTokenCoordinator!.dispose());
    }
    if (_ownedDependencies != null) {
      unawaited(
        _ownedDependencies!.dispose(
          closeSessionCubit: widget.authSessionCubit == null,
          disposeNotifier: widget.sessionExpiryNotifier == null,
        ),
      );
    } else {
      if (_ownedSessionCubit != null) {
        unawaited(_ownedSessionCubit!.close());
      }
      if (_ownedExpiryNotifier != null) {
        unawaited(_ownedExpiryNotifier!.dispose());
      }
      _ownedFallbackDioClient?.dio.close();
      _ownedFallbackRefreshDio?.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appShell = BlocListener<AuthSessionCubit, AuthSessionState>(
      listener: (_, state) {
        _syncCartWithSession(state);
        _syncNotificationsWithSession(state);
        if (state is AuthSessionGuest &&
            state.notice != null &&
            state.notice!.trim().isNotEmpty) {
          _scaffoldMessengerKey.currentState?.showSnackBar(
            SnackBar(content: Text(state.notice!)),
          );
          _sessionCubit.clearNotice();
        }
      },
      child: MaterialApp.router(
        title: 'Tunas Mekar Jaya',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _scaffoldMessengerKey,
        theme: AppTheme.light,
        themeMode: ThemeMode.light,
        routerConfig: _router,
      ),
    );

    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthSessionCubit>.value(value: _sessionCubit),
        if (_cartCubit != null)
          BlocProvider<CartCubit>.value(value: _cartCubit!),
        if (_unreadNotificationsCubit != null)
          BlocProvider<UnreadNotificationsCubit>.value(
            value: _unreadNotificationsCubit!,
          ),
      ],
      child: appShell,
    );
  }
}
