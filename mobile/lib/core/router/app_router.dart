import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/router/go_router_refresh_stream.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_form_page.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_list_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_catalog_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_category_list_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_product_form_page.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_ops_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_dashboard_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_staff_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/pages/admin_staff_list_page.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/pages/admin_store_settings_page.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_dashboard_section.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/domain/admin_reports_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/cubit/owner_sales_report_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_reports/presentation/pages/admin_owner_reports_page.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/change_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/login_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/register_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/reset_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/splash_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/cart_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/checkout_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/order_created_page.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/pages/health_check_page.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/pages/help_center_page.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/pages/notifications_inbox_page.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/admin_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_orders_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/owner_cancellations_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/admin_orders_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_orders_page.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/owner_cancellations_page.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_entities.dart';
import 'package:tunas_mekar_jaya/features/payment/domain/payment_repository.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/cubit/payment_status_cubit.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_snap_page.dart';
import 'package:tunas_mekar_jaya/features/payment/presentation/pages/payment_status_page.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/device_review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/admin_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/product_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/write_review_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/admin_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/product_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/write_review_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/account_tab_view.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/shell_placeholder_view.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/customer_favorites_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_explore_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_home_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/customer_favorites_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_explore_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_home_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_product_detail_page.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/cubit/owner_vouchers_cubit.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/pages/admin_owner_vouchers_page.dart';

/// Konfigurasi GoRouter terpusat dengan RBAC Guard, Etalase 4 Tab, & Mode Admin.
class AppRouter {
  const AppRouter._();

  static const Set<String> _authPaths = {
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
    AppRoutes.resetPassword,
  };

  static bool _isCustomerProtectedPath(String location) {
    return location == AppRoutes.cart ||
        location == AppRoutes.checkout ||
        location == AppRoutes.orderCreated ||
        location.startsWith('${AppRoutes.orders}/') ||
        location == AppRoutes.notifications ||
        location.startsWith('${AppRoutes.account}/');
  }

  static GoRouter create({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    required HealthRepository healthRepository,
    required ProfileRepository profileRepository,
    required AddressRepository addressRepository,
    required HelpRepository helpRepository,
    required UrlLauncherService urlLauncherService,
    required AdminCatalogRepository adminCatalogRepository,
    required ProductImagePickerService productImagePickerService,
    required GoRouterRefreshStream refreshListenable,
    AdminOpsRepository? adminOpsRepository,
    StorefrontRepository? storefrontRepository,
    CartCheckoutRepository? cartCheckoutRepository,
    CartCubit? cartCubit,
    PaymentRepository? paymentRepository,
    SnapWebViewWidgetBuilder? snapWebViewBuilder,
    OrdersRepository? ordersRepository,
    NotificationsRepository? notificationsRepository,
    UnreadNotificationsCubit? unreadNotificationsCubit,
    ReviewsRepository? reviewsRepository,
    ReviewPhotoPickerService? reviewPhotoPickerService,
    VouchersRepository? vouchersRepository,
    AdminReportsRepository? adminReportsRepository,
    ValueNotifier<int>? customerOrdersRefreshSignal,
    ValueNotifier<int>? adminOrdersRefreshSignal,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    String? initialLocation,
  }) {
    return GoRouter(
      initialLocation: initialLocation ?? AppRoutes.root,
      refreshListenable: refreshListenable,
      redirect: (context, state) => _guardRedirect(
        sessionState: authSessionCubit.state,
        state: state,
      ),
      errorBuilder: (context, state) => _NotFoundPage(
        onBackHome: () => context.go(AppRoutes.home),
      ),
      routes: [
        GoRoute(
          path: AppRoutes.root,
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: AppRoutes.splash,
          builder: (_, _) => const SplashPage(),
        ),
        GoRoute(
          path: AppRoutes.diagnosticsHealth,
          builder: (_, _) => BlocProvider<HealthCheckCubit>(
            create: (_) => HealthCheckCubit(healthRepository),
            child: const HealthCheckPage(),
          ),
        ),
        ..._buildAuthRoutes(
          authSessionCubit: authSessionCubit,
          authRepository: authRepository,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
        _buildCustomerShellRoute(
          authSessionCubit,
          storefrontRepository: storefrontRepository,
          ordersRepository: ordersRepository,
          cartCubit: cartCubit,
          customerOrdersRefreshSignal: customerOrdersRefreshSignal,
        ),
        ..._buildProfileAddressHelpRoutes(
          authSessionCubit: authSessionCubit,
          profileRepository: profileRepository,
          addressRepository: addressRepository,
          helpRepository: helpRepository,
          urlLauncherService: urlLauncherService,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
        if (reviewsRepository != null)
          GoRoute(
            path: AppRoutes.productReviews,
            builder: (context, state) {
              final idOrSlug = state.pathParameters['idOrSlug'] ?? '';
              final productTitle = state.extra is String
                  ? state.extra as String
                  : null;
              return BlocProvider<ProductReviewsCubit>(
                create: (_) => ProductReviewsCubit(
                  repository: reviewsRepository,
                  idOrSlug: idOrSlug,
                )..loadReviews(),
                child: ProductReviewsPage(
                  productTitle: productTitle,
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.productDetailPath(idOrSlug)),
                ),
              );
            },
          ),
        if (storefrontRepository != null) ...[
          GoRoute(
            path: AppRoutes.explore,
            builder: (context, state) {
              final catId =
                  int.tryParse(state.uri.queryParameters['category_id'] ?? '');
              final search = state.uri.queryParameters['search'] ?? '';
              return BlocProvider<StorefrontExploreCubit>(
                create: (_) => StorefrontExploreCubit(
                  storefrontRepository,
                  initialQuery: StorefrontFilterQuery(
                    search: search,
                    categoryId: catId,
                  ),
                )..initialize(),
                child: StorefrontExplorePage(
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.home),
                  onOpenProduct: (p) =>
                      context.push(AppRoutes.productDetailPath(p.slug)),
                ),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.productDetail,
            builder: (context, state) {
              final idOrSlug = state.pathParameters['idOrSlug'] ?? '';
              final session = context.watch<AuthSessionCubit>().state;
              final isCustomer = session is AuthSessionAuthenticated &&
                  session.user.role == AuthUserRole.customer;
              return BlocProvider<StorefrontDetailCubit>(
                create: (_) => StorefrontDetailCubit(storefrontRepository)
                  ..loadDetail(idOrSlug),
                child: StorefrontProductDetailPage(
                  idOrSlug: idOrSlug,
                  isAuthenticatedCustomer: isCustomer,
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.home),
                  onViewAllReviews: reviewsRepository == null
                      ? null
                      : () => context.push(AppRoutes.productReviewsPath(idOrSlug)),
                  onRequireLogin: () => context.go(
                    AppRoutes.loginWithRedirect(
                      AppRoutes.productDetailPath(idOrSlug),
                    ),
                  ),
                  onOpenProduct: (p) =>
                      context.push(AppRoutes.productDetailPath(p.slug)),
                  onAddToCart: (p) async {
                    if (cartCubit == null) {
                      scaffoldMessengerKey?.currentState?.showSnackBar(
                        SnackBar(
                          content: Text(
                            '"${p.name}" siap ditambahkan ke Keranjang.',
                          ),
                        ),
                      );
                      return;
                    }
                    final ok =
                        await cartCubit.addItem(productId: p.id, quantity: 1);
                    final feedback = cartCubit.state.actionFailure?.message ??
                        (ok
                            ? '"${p.name}" ditambahkan ke Keranjang.'
                            : 'Gagal menambahkan ke Keranjang.');
                    scaffoldMessengerKey?.currentState?.showSnackBar(
                      SnackBar(content: Text(feedback)),
                    );
                    cartCubit.clearFeedback();
                  },
                  onBuyNow: (p) {
                    if (cartCheckoutRepository == null) {
                      context.push(AppRoutes.cart);
                      return;
                    }
                    context.push(
                      AppRoutes.checkout,
                      extra: CheckoutArgs.buyNow(product: p, quantity: 1),
                    );
                  },
                ),
              );
            },
          ),
        ],
        GoRoute(
          path: AppRoutes.accountChangePassword,
          builder: (context, _) => _buildChangePasswordScreen(
            context: context,
            authRepository: authRepository,
            scaffoldMessengerKey: scaffoldMessengerKey,
            fallbackRoute: AppRoutes.account,
          ),
        ),
        GoRoute(
          path: AppRoutes.cart,
          builder: (context, _) {
            if (cartCubit == null || cartCheckoutRepository == null) {
              return _SecondaryCustomerPage(
                title: 'Keranjang Belanja',
                icon: Icons.shopping_bag_outlined,
                heading: 'Keranjang Belanja Masih Kosong',
                subtitle:
                    'Tambahkan tanaman hias atau perlengkapan berkebun dari katalog kami.',
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.home),
              );
            }
            return CartPage(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onExplore: () => context.go(
                storefrontRepository != null
                    ? AppRoutes.explore
                    : AppRoutes.home,
              ),
              onCheckout: (args) =>
                  context.push(AppRoutes.checkout, extra: args),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.checkout,
          redirect: (_, state) {
            final extra = state.extra;
            if (cartCheckoutRepository == null ||
                extra is! CheckoutArgs ||
                extra.items.isEmpty) {
              return AppRoutes.cart;
            }
            return null;
          },
          builder: (context, state) {
            final args = state.extra! as CheckoutArgs;
            return BlocProvider<CheckoutCubit>(
              create: (_) => CheckoutCubit(
                cartCheckoutRepository: cartCheckoutRepository!,
                addressRepository: addressRepository,
                args: args,
              )..initialize(),
              child: CheckoutPage(
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.cart),
                onAddAddress: () async {
                  final saved =
                      await context.push<bool>(AppRoutes.accountAddressesNew);
                  return saved == true;
                },
                onOrderCreated: (order) {
                  if (args.mode == CheckoutMode.cart) {
                    cartCubit?.loadCart();
                  }
                  if (paymentRepository != null) {
                    context.go(
                      AppRoutes.orderPaymentPath(order.id),
                      extra: OrderPaymentArgs(
                        initialOrder: order,
                        autoOpenSnap: true,
                      ),
                    );
                  } else {
                    context.go(AppRoutes.orderCreated, extra: order);
                  }
                },
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.orderCreated,
          redirect: (_, state) {
            if (state.extra is! OrderSummary) {
              return AppRoutes.home;
            }
            return null;
          },
          builder: (context, state) {
            final order = state.extra! as OrderSummary;
            return OrderCreatedPage(
              order: order,
              onViewOrders: () {
                customerOrdersRefreshSignal?.value++;
                context.go(AppRoutes.orders);
              },
              onBackHome: () => context.go(AppRoutes.home),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.orderPayment,
          builder: (context, state) {
            final orderId = int.tryParse(state.pathParameters['id'] ?? '');
            if (orderId == null || orderId <= 0) {
              return _NotFoundPage(
                onBackHome: () => context.go(AppRoutes.home),
              );
            }
            if (paymentRepository == null) {
              return _SecondaryCustomerPage(
                title: 'Status Pembayaran',
                icon: Icons.payments_outlined,
                heading: 'Layanan Pembayaran Tidak Tersedia',
                subtitle: 'Konfigurasi modul pembayaran belum diinisialisasi.',
                onBack: () => context.go(AppRoutes.home),
              );
            }

            final extra = state.extra;
            OrderSummary? initialOrder;
            var autoOpenSnap = false;
            if (extra is OrderPaymentArgs) {
              initialOrder = extra.initialOrder;
              autoOpenSnap = extra.autoOpenSnap;
            } else if (extra is OrderSummary) {
              initialOrder = extra;
            }

            return BlocProvider<PaymentStatusCubit>(
              create: (_) => PaymentStatusCubit(
                orderId: orderId,
                repository: paymentRepository,
              )..initialize(
                  initialOrder: initialOrder,
                  autoOpenSnap: autoOpenSnap,
                ),
              child: PaymentStatusPage(
                onOpenSnap: (id, snapUrl) async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => PaymentSnapPage(
                        snapUrl: snapUrl,
                        urlLauncherService: urlLauncherService,
                        webViewBuilder: snapWebViewBuilder,
                      ),
                    ),
                  );
                  return result ?? true;
                },
                onViewOrders: () {
                  customerOrdersRefreshSignal?.value++;
                  context.go(AppRoutes.orders);
                },
                onBackHome: () {
                  if (context.canPop()) {
                    context.pop(true);
                  } else {
                    customerOrdersRefreshSignal?.value++;
                    context.go(AppRoutes.home);
                  }
                },
                onExplore: () => context.go(AppRoutes.explore),
              ),
            );
          },
        ),
        if (reviewsRepository != null)
          GoRoute(
            path: AppRoutes.customerWriteReview,
            builder: (context, state) {
              final orderId = int.tryParse(state.pathParameters['orderId'] ?? '');
              final itemId = int.tryParse(state.pathParameters['itemId'] ?? '');
              if (orderId == null || orderId <= 0 || itemId == null || itemId <= 0) {
                return _NotFoundPage(
                  onBackHome: () => context.go(AppRoutes.orders),
                );
              }
              final itemSummary = state.extra is OrderItemSummary
                  ? state.extra as OrderItemSummary
                  : null;
              final picker =
                  reviewPhotoPickerService ?? DeviceReviewPhotoPickerService();
              return BlocProvider<WriteReviewCubit>(
                create: (_) => WriteReviewCubit(
                  repository: reviewsRepository,
                  photoPicker: picker,
                  orderId: orderId,
                  orderItemId: itemId,
                ),
                child: WriteReviewPage(
                  orderId: orderId,
                  orderItemId: itemId,
                  itemSummary: itemSummary,
                  ordersRepository: ordersRepository,
                  onBack: () => context.canPop()
                      ? context.pop(false)
                      : context.go(AppRoutes.customerOrderDetailPath(orderId)),
                  onSubmitted: (_) {
                    scaffoldMessengerKey?.currentState?.showSnackBar(
                      const SnackBar(
                        content: Text('Ulasan kamu berhasil dikirim. Terima kasih!'),
                      ),
                    );
                    if (context.canPop()) {
                      context.pop(true);
                    } else {
                      context.go(AppRoutes.customerOrderDetailPath(orderId));
                    }
                  },
                ),
              );
            },
          ),
        GoRoute(
          path: AppRoutes.customerOrderDetail,
          builder: (context, state) {
            final orderId = int.tryParse(state.pathParameters['id'] ?? '');
            if (orderId == null || orderId <= 0) {
              return _NotFoundPage(
                onBackHome: () => context.go(AppRoutes.orders),
              );
            }
            if (ordersRepository == null) {
              return _SecondaryCustomerPage(
                title: 'Detail Pesanan',
                icon: Icons.receipt_long_outlined,
                heading: 'Layanan Pesanan Tidak Tersedia',
                subtitle: 'Modul pelacakan pesanan belum diinisialisasi.',
                onBack: () =>
                    context.canPop() ? context.pop() : context.go(AppRoutes.orders),
              );
            }

            return BlocProvider<CustomerOrderDetailCubit>(
              create: (_) => CustomerOrderDetailCubit(
                orderId: orderId,
                repository: ordersRepository,
              )..loadDetail(),
              child: Builder(
                builder: (innerContext) => CustomerOrderDetailPage(
                  onBack: () => innerContext.canPop()
                      ? innerContext.pop()
                      : innerContext.go(AppRoutes.orders),
                  onPayOrder: (order) async {
                    await innerContext.push<bool>(
                      AppRoutes.orderPaymentPath(order.id),
                      extra: OrderPaymentArgs(
                        initialOrder: order,
                        autoOpenSnap: false,
                      ),
                    );
                    if (innerContext.mounted) {
                      await innerContext
                          .read<CustomerOrderDetailCubit>()
                          .loadDetail(showLoading: false);
                    }
                  },
                  onBuyAgainSuccess: (res) {
                    cartCubit?.replaceCartSummary(
                      res.cart,
                      selectProductIds: res.addedItems.map((e) => e.productId),
                    );
                  },
                  onWriteReview: reviewsRepository == null
                      ? null
                      : (order, item) => innerContext.push<bool>(
                            AppRoutes.customerWriteReviewPath(order.id, item.id),
                            extra: item,
                          ),
                  onOrderUpdated: () => customerOrdersRefreshSignal?.value++,
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.notifications,
          builder: (context, _) {
            final session = context.read<AuthSessionCubit>().state;
            final isAdmin =
                session is AuthSessionAuthenticated && session.user.isAdmin;
            final userRole = session is AuthSessionAuthenticated
                ? session.user.role
                : AuthUserRole.customer;
            final repo = notificationsRepository;
            void handleBack() {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(isAdmin ? AppRoutes.admin : AppRoutes.home);
              }
            }

            if (repo == null) {
              return _SecondaryCustomerPage(
                title: 'Notifikasi',
                icon: Icons.notifications_outlined,
                heading: 'Belum Ada Notifikasi',
                subtitle:
                    'Pembaruan status pesanan dan informasi pengiriman akan muncul di sini.',
                onBack: handleBack,
              );
            }

            return BlocProvider<NotificationsInboxCubit>(
              create: (_) => NotificationsInboxCubit(
                repo,
                unreadCubit: unreadNotificationsCubit,
              )..loadNotifications(),
              child: NotificationsInboxPage(
                userRole: userRole,
                onBack: handleBack,
                onNavigateToTarget: (route) => context.push(route),
              ),
            );
          },
        ),
        ..._buildAdminRoutes(
          authSessionCubit: authSessionCubit,
          authRepository: authRepository,
          adminCatalogRepository: adminCatalogRepository,
          productImagePickerService: productImagePickerService,
          adminOpsRepository: adminOpsRepository,
          ordersRepository: ordersRepository,
          notificationsRepository: notificationsRepository,
          reviewsRepository: reviewsRepository,
          vouchersRepository: vouchersRepository,
          adminReportsRepository: adminReportsRepository,
          adminOrdersRefreshSignal: adminOrdersRefreshSignal,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
      ],
    );
  }

  static bool _isAdminPath(String location) {
    return location == AppRoutes.admin ||
        location.startsWith('${AppRoutes.admin}/');
  }

  static String? _guardRedirect({
    required AuthSessionState sessionState,
    required GoRouterState state,
  }) {
    final rawLocation = state.matchedLocation;
    final location = rawLocation.length > 1 && rawLocation.endsWith('/')
        ? rawLocation.substring(0, rawLocation.length - 1)
        : rawLocation;
    if (state.error != null || location == AppRoutes.diagnosticsHealth) {
      return null;
    }
    if (location == AppRoutes.root) {
      return AppRoutes.splash;
    }

    if (sessionState is AuthSessionBootstrapping) {
      return location == AppRoutes.splash
          ? null
          : AppRoutes.splashWithRedirect(location);
    }

    if (sessionState is AuthSessionGuest) {
      if (location == AppRoutes.splash) {
        return sanitizeCustomerRedirect(state.uri.queryParameters['redirect']);
      }
      if (_isCustomerProtectedPath(location)) {
        return AppRoutes.loginWithRedirect(location);
      }
      if (_isAdminPath(location)) {
        return AppRoutes.login;
      }
      return null;
    }

    if (sessionState is AuthSessionAuthenticated) {
      final user = sessionState.user;
      if (user.isAdmin) {
        if (location == AppRoutes.splash) {
          final redirect = state.uri.queryParameters['redirect'];
          if (redirect == AppRoutes.notifications) {
            return AppRoutes.notifications;
          }
          return AppRoutes.admin;
        }
        if (!_isAdminPath(location) && location != AppRoutes.notifications) {
          return AppRoutes.admin;
        }
        if (user.role == AuthUserRole.staff &&
            location.startsWith(AppRoutes.adminOwnerPrefix)) {
          return AppRoutes.admin;
        }
        return null;
      }

      if (location == AppRoutes.splash || _authPaths.contains(location)) {
        return sanitizeCustomerRedirect(state.uri.queryParameters['redirect']);
      }
      if (_isAdminPath(location)) {
        return AppRoutes.home;
      }
    }

    return null;
  }

  static List<RouteBase> _buildProfileAddressHelpRoutes({
    required AuthSessionCubit authSessionCubit,
    required ProfileRepository profileRepository,
    required AddressRepository addressRepository,
    required HelpRepository helpRepository,
    required UrlLauncherService urlLauncherService,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    return [
      GoRoute(
        path: AppRoutes.help,
        builder: (context, _) => BlocProvider<HelpCubit>(
          create: (_) => HelpCubit(helpRepository)..loadStoreHelp(),
          child: HelpCenterPage(
            urlLauncherService: urlLauncherService,
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountEditProfile,
        builder: (context, _) {
          final session = context.read<AuthSessionCubit>().state;
          if (session is! AuthSessionAuthenticated) {
            return const SizedBox.shrink();
          }
          return BlocProvider<EditProfileCubit>(
            create: (_) => EditProfileCubit(profileRepository),
            child: EditProfilePage(
              initialUser: session.user,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.account),
              onSuccess: (updatedUser) {
                authSessionCubit.updateAuthenticatedUser(updatedUser);
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(
                    content: Text('Profil berhasil diperbarui.'),
                  ),
                );
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.account);
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.accountAddresses,
        builder: (_, _) => BlocProvider<AddressListCubit>(
          create: (_) => AddressListCubit(addressRepository)..loadAddresses(),
          child: Builder(
            builder: (innerContext) => AddressListPage(
              onBack: () => innerContext.canPop()
                  ? innerContext.pop()
                  : innerContext.go(AppRoutes.account),
              onAddAddress: () async {
                final changed = await innerContext.push<bool>(
                  AppRoutes.accountAddressesNew,
                );
                if (changed == true && innerContext.mounted) {
                  await innerContext.read<AddressListCubit>().loadAddresses();
                }
              },
              onEditAddress: (address) async {
                final changed = await innerContext.push<bool>(
                  AppRoutes.accountAddressEditPath(address.id),
                  extra: address,
                );
                if (changed == true && innerContext.mounted) {
                  await innerContext.read<AddressListCubit>().loadAddresses();
                }
              },
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountAddressesNew,
        builder: (context, _) => BlocProvider<AddressFormCubit>(
          create: (_) =>
              AddressFormCubit(addressRepository)..initializeCreate(),
          child: AddressFormPage(
            isEditMode: false,
            onBack: () => context.canPop()
                ? context.pop(false)
                : context.go(AppRoutes.accountAddresses),
            onSaved: () {
              scaffoldMessengerKey?.currentState?.showSnackBar(
                const SnackBar(content: Text('Alamat berhasil disimpan.')),
              );
              if (context.canPop()) {
                context.pop(true);
              } else {
                context.go(AppRoutes.accountAddresses);
              }
            },
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountAddressEdit,
        builder: (context, state) {
          final addressId = int.tryParse(state.pathParameters['id'] ?? '');
          if (addressId == null || addressId <= 0) {
            return _NotFoundPage(
              onBackHome: () => context.go(AppRoutes.accountAddresses),
            );
          }
          final initialAddress =
              state.extra is UserAddress ? state.extra! as UserAddress : null;
          return BlocProvider<AddressFormCubit>(
            create: (_) => AddressFormCubit(addressRepository)
              ..initializeEdit(
                addressId: addressId,
                initialAddress: initialAddress,
              ),
            child: AddressFormPage(
              isEditMode: true,
              editAddressId: addressId,
              onBack: () => context.canPop()
                  ? context.pop(false)
                  : context.go(AppRoutes.accountAddresses),
              onSaved: () {
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(content: Text('Alamat berhasil diperbarui.')),
                );
                if (context.canPop()) {
                  context.pop(true);
                } else {
                  context.go(AppRoutes.accountAddresses);
                }
              },
            ),
          );
        },
      ),
    ];
  }

  static List<RouteBase> _buildAuthRoutes({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    return [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) {
          final rawRedirect = state.uri.queryParameters['redirect'];
          return BlocProvider<LoginCubit>(
            create: (_) => LoginCubit(authRepository),
            child: LoginPage(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onForgotPassword: () => context.push(AppRoutes.forgotPassword),
              onRegister: () =>
                  context.go(AppRoutes.registerWithRedirect(rawRedirect)),
              onLoginSuccess: (user) {
                authSessionCubit.onAuthenticated(user);
                if (user.isAdmin) {
                  context.go(AppRoutes.admin);
                  return;
                }
                context.go(sanitizeCustomerRedirect(rawRedirect));
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) {
          final rawRedirect = state.uri.queryParameters['redirect'];
          return BlocProvider<RegisterCubit>(
            create: (_) => RegisterCubit(authRepository),
            child: RegisterPage(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onLogin: () =>
                  context.go(AppRoutes.loginWithRedirect(rawRedirect)),
              onRegisterSuccess: (user) {
                authSessionCubit.onAuthenticated(user);
                context.go(sanitizeCustomerRedirect(rawRedirect));
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, _) => BlocProvider<ForgotPasswordCubit>(
          create: (_) => ForgotPasswordCubit(authRepository),
          child: ForgotPasswordPage(
            onOtpSent: (email) => context.push(
              AppRoutes.resetPassword,
              extra: ResetPasswordArgs(email: email, otpJustSent: true),
            ),
            onAlreadyHaveOtp: (email) => context.push(
              AppRoutes.resetPassword,
              extra: ResetPasswordArgs(email: email, otpJustSent: false),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) {
          final args = state.extra is ResetPasswordArgs
              ? state.extra as ResetPasswordArgs
              : const ResetPasswordArgs();
          return BlocProvider<ResetPasswordCubit>(
            create: (_) => ResetPasswordCubit(
              authRepository,
              otpJustSent: args.otpJustSent,
            ),
            child: ResetPasswordPage(
              initialEmail: args.email,
              onResetSuccess: () {
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Kata sandi berhasil diperbarui. Silakan masuk kembali.',
                    ),
                  ),
                );
                context.go(AppRoutes.login);
              },
            ),
          );
        },
      ),
    ];
  }

  static StatefulShellRoute _buildCustomerShellRoute(
    AuthSessionCubit authSessionCubit, {
    StorefrontRepository? storefrontRepository,
    OrdersRepository? ordersRepository,
    CartCubit? cartCubit,
    ValueNotifier<int>? customerOrdersRefreshSignal,
  }) {
    return StatefulShellRoute.indexedStack(
      builder: (context, _, navigationShell) => CustomerShellPage(
        currentIndex: navigationShell.currentIndex,
        onSelectTab: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        onOpenCart: () => context.push(AppRoutes.cart),
        onOpenNotifications: () => context.push(AppRoutes.notifications),
        onLogin: (fromPath) =>
            context.go(AppRoutes.loginWithRedirect(fromPath)),
        onRegister: (fromPath) =>
            context.go(AppRoutes.registerWithRedirect(fromPath)),
        onChangePassword: () => context.push(AppRoutes.accountChangePassword),
        onOpenHelp: () => context.push(AppRoutes.help),
        child: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, _) {
                final session = context.watch<AuthSessionCubit>().state;
                final greeting = session is AuthSessionAuthenticated
                    ? session.user.name
                    : null;
                if (storefrontRepository == null) {
                  return HomeCatalogPreviewBody(greetingName: greeting);
                }
                return BlocProvider<StorefrontHomeCubit>(
                  create: (_) =>
                      StorefrontHomeCubit(storefrontRepository)..loadHighlights(),
                  child: StorefrontHomePage(
                    greetingName: greeting,
                    onOpenExplore: () => context.push(AppRoutes.explore),
                    onSelectCategory: (catId) =>
                        context.push(AppRoutes.exploreCategoryPath(catId)),
                    onOpenProduct: (p) =>
                        context.push(AppRoutes.productDetailPath(p.slug)),
                  ),
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.favorites,
              builder: (context, _) {
                if (storefrontRepository == null) {
                  return ShellPlaceholderView(
                    icon: Icons.favorite_border,
                    title: 'Belum Ada Tanaman Favorit',
                    subtitle:
                        'Daftar tanaman yang kamu simpan akan tampil di sini saat fitur katalog aktif.',
                    actionLabel: 'Jelajahi Beranda',
                    onAction: () => context.go(AppRoutes.home),
                  );
                }
                return BlocProvider<CustomerFavoritesCubit>(
                  create: (_) => CustomerFavoritesCubit(storefrontRepository)
                    ..loadFavorites(),
                  child: CustomerFavoritesPage(
                    onOpenProduct: (p) =>
                        context.push(AppRoutes.productDetailPath(p.slug)),
                    onExplore: () => context.push(AppRoutes.explore),
                  ),
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.orders,
              builder: (context, _) {
                if (ordersRepository == null) {
                  return ShellPlaceholderView(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum Ada Pesanan Aktif',
                    subtitle:
                        'Riwayat transaksi dan pelacakan pengiriman akan tampil di sini setelah kamu berbelanja.',
                    actionLabel: 'Jelajahi Beranda',
                    onAction: () => context.go(AppRoutes.home),
                  );
                }
                final session = context.watch<AuthSessionCubit>().state;
                if (session is! AuthSessionAuthenticated) {
                  return const SizedBox.shrink();
                }
                return KeyedSubtree(
                  key: ValueKey('orders_tab_${session.user.id}'),
                  child: BlocProvider<CustomerOrdersCubit>(
                    create: (_) =>
                        CustomerOrdersCubit(ordersRepository)..loadOrders(),
                    child: Builder(
                      builder: (innerContext) => CustomerOrdersPage(
                        refreshSignal: customerOrdersRefreshSignal,
                        onExploreCatalog: () => innerContext.go(
                          storefrontRepository != null
                              ? AppRoutes.explore
                              : AppRoutes.home,
                        ),
                        onOpenDetail: (order) async {
                          await innerContext.push(
                            AppRoutes.customerOrderDetailPath(order.id),
                          );
                          if (innerContext.mounted) {
                            await innerContext
                                .read<CustomerOrdersCubit>()
                                .refresh();
                          }
                        },
                        onPayOrder: (order) async {
                          await innerContext.push<bool>(
                            AppRoutes.orderPaymentPath(order.id),
                            extra: OrderPaymentArgs(
                              initialOrder: order,
                              autoOpenSnap: false,
                            ),
                          );
                          if (innerContext.mounted) {
                            await innerContext
                                .read<CustomerOrdersCubit>()
                                .refresh();
                          }
                        },
                        onBuyAgainSuccess: (res) {
                          cartCubit?.replaceCartSummary(
                            res.cart,
                            selectProductIds:
                                res.addedItems.map((e) => e.productId),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.account,
              builder: (context, _) {
                final session = context.watch<AuthSessionCubit>().state;
                if (session is AuthSessionAuthenticated) {
                  return AccountTabView(
                    user: session.user,
                    onEditProfile: () =>
                        context.push(AppRoutes.accountEditProfile),
                    onAddresses: () => context.push(AppRoutes.accountAddresses),
                    onHelp: () => context.push(AppRoutes.help),
                    onChangePassword: () =>
                        context.push(AppRoutes.accountChangePassword),
                    onLogout: authSessionCubit.logout,
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ],
    );
  }

  static List<RouteBase> _buildAdminRoutes({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    required AdminCatalogRepository adminCatalogRepository,
    required ProductImagePickerService productImagePickerService,
    AdminOpsRepository? adminOpsRepository,
    OrdersRepository? ordersRepository,
    NotificationsRepository? notificationsRepository,
    ReviewsRepository? reviewsRepository,
    VouchersRepository? vouchersRepository,
    AdminReportsRepository? adminReportsRepository,
    ValueNotifier<int>? adminOrdersRefreshSignal,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    final shellPaths = [
      AppRoutes.admin,
      if (ordersRepository == null) AppRoutes.adminOrders,
      if (reviewsRepository == null) AppRoutes.adminReviews,
      if (ordersRepository == null) AppRoutes.adminOwnerCancellations,
      if (vouchersRepository == null) AppRoutes.adminOwnerVouchers,
      if (adminOpsRepository == null) AppRoutes.adminOwnerStaff,
      if (adminOpsRepository == null) AppRoutes.adminOwnerSettings,
      if (adminReportsRepository == null) AppRoutes.adminOwnerReports,
    ];

    return [
      for (final path in shellPaths)
        GoRoute(
          path: path,
          builder: (context, state) {
            final session = context.watch<AuthSessionCubit>().state;
            if (session is! AuthSessionAuthenticated) {
              return const SizedBox.shrink();
            }
            final showDashboard =
                path == AppRoutes.admin && adminOpsRepository != null;
            return AdminShellPage(
              user: session.user,
              currentPath: state.matchedLocation,
              dashboardSection: showDashboard
                  ? BlocProvider<AdminDashboardCubit>(
                      create: (_) =>
                          AdminDashboardCubit(adminOpsRepository)..loadSummary(),
                      child: AdminDashboardSection(
                        onOpenCatalog: () => context.go(AppRoutes.adminCatalog),
                      ),
                    )
                  : null,
              onSelectModule: (target) => context.go(target),
              onChangePassword: () =>
                  context.push(AppRoutes.adminChangePassword),
              onOpenNotifications: notificationsRepository != null
                  ? () => context.push(AppRoutes.notifications)
                  : null,
              onLogout: authSessionCubit.logout,
            );
          },
        ),
      if (adminOpsRepository != null) ...[
        GoRoute(
          path: AppRoutes.adminOwnerSettings,
          builder: (context, _) => BlocProvider<AdminStoreSettingsCubit>(
            create: (_) =>
                AdminStoreSettingsCubit(adminOpsRepository)..loadSettings(),
            child: AdminStoreSettingsPage(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.admin),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOwnerStaff,
          builder: (context, _) => BlocProvider<AdminStaffCubit>(
            create: (_) => AdminStaffCubit(adminOpsRepository)..loadStaff(),
            child: AdminStaffListPage(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.admin),
            ),
          ),
        ),
      ],
      if (vouchersRepository != null)
        GoRoute(
          path: AppRoutes.adminOwnerVouchers,
          builder: (context, _) => BlocProvider<OwnerVouchersCubit>(
            create: (_) =>
                OwnerVouchersCubit(repository: vouchersRepository)
                  ..loadVouchers(),
            child: AdminOwnerVouchersPage(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.admin),
            ),
          ),
        ),
      if (adminReportsRepository != null)
        GoRoute(
          path: AppRoutes.adminOwnerReports,
          builder: (context, _) => BlocProvider<OwnerSalesReportCubit>(
            create: (_) =>
                OwnerSalesReportCubit(repository: adminReportsRepository)
                  ..loadReport(),
            child: AdminOwnerReportsPage(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.admin),
            ),
          ),
        ),
      if (reviewsRepository != null)
        GoRoute(
          path: AppRoutes.adminReviews,
          builder: (context, _) {
            final session = context.read<AuthSessionCubit>().state;
            final isOwner = session is AuthSessionAuthenticated &&
                session.user.role == AuthUserRole.owner;
            return BlocProvider<AdminReviewsCubit>(
              create: (_) =>
                  AdminReviewsCubit(repository: reviewsRepository)..loadReviews(),
              child: AdminReviewsPage(
                isOwner: isOwner,
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.admin),
              ),
            );
          },
        ),
      if (ordersRepository != null) ...[
        GoRoute(
          path: AppRoutes.adminOwnerCancellations,
          builder: (context, _) => BlocProvider<OwnerCancellationsCubit>(
            create: (_) =>
                OwnerCancellationsCubit(ordersRepository)..loadCancellations(),
            child: OwnerCancellationsPage(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.admin),
              onMutationSuccess: () => adminOrdersRefreshSignal?.value++,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOrders,
          builder: (_, _) => BlocProvider<AdminOrdersCubit>(
            create: (_) => AdminOrdersCubit(ordersRepository)..loadOrders(),
            child: Builder(
              builder: (innerContext) => AdminOrdersPage(
                refreshSignal: adminOrdersRefreshSignal,
                onBack: () => innerContext.canPop()
                    ? innerContext.pop()
                    : innerContext.go(AppRoutes.admin),
                onOpenDetail: (order) async {
                  await innerContext.push(
                    AppRoutes.adminOrderDetailPath(order.id),
                  );
                  if (innerContext.mounted) {
                    await innerContext.read<AdminOrdersCubit>().refresh();
                  }
                },
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOrderDetail,
          builder: (context, state) {
            final orderId = int.tryParse(state.pathParameters['id'] ?? '');
            if (orderId == null || orderId <= 0) {
              return _NotFoundPage(
                onBackHome: () => context.go(AppRoutes.adminOrders),
              );
            }
            return BlocProvider<AdminOrderDetailCubit>(
              create: (_) => AdminOrderDetailCubit(
                orderId: orderId,
                repository: ordersRepository,
              )..loadDetail(),
              child: AdminOrderDetailPage(
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.adminOrders),
                onOrderUpdated: () => adminOrdersRefreshSignal?.value++,
              ),
            );
          },
        ),
      ] else ...[
        GoRoute(
          path: AppRoutes.adminOrderDetail,
          builder: (context, _) => _SecondaryCustomerPage(
            title: 'Detail Pesanan Admin',
            icon: Icons.inventory_2_outlined,
            heading: 'Layanan Pesanan Belum Aktif',
            subtitle: 'Modul kelola pesanan admin belum diinisialisasi.',
            onBack: () => context.go(AppRoutes.admin),
          ),
        ),
      ],
      GoRoute(
        path: AppRoutes.adminCatalog,
        builder: (_, _) => BlocProvider<AdminCatalogListCubit>(
          create: (_) =>
              AdminCatalogListCubit(adminCatalogRepository)..loadProducts(),
          child: Builder(
            builder: (innerContext) => AdminCatalogPage(
              onBack: () => innerContext.canPop()
                  ? innerContext.pop()
                  : innerContext.go(AppRoutes.admin),
              onOpenCategories: () =>
                  innerContext.push(AppRoutes.adminCatalogCategories),
              onAddProduct: () async {
                final changed =
                    await innerContext.push<bool>(AppRoutes.adminCatalogNew);
                if (changed == true && innerContext.mounted) {
                  await innerContext
                      .read<AdminCatalogListCubit>()
                      .loadProducts();
                }
              },
              onEditProduct: (product) async {
                final changed = await innerContext.push<bool>(
                  AppRoutes.adminCatalogEditPath(product.id),
                );
                if (changed == true && innerContext.mounted) {
                  await innerContext
                      .read<AdminCatalogListCubit>()
                      .loadProducts();
                }
              },
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.adminCatalogCategories,
        builder: (context, _) => BlocProvider<AdminCategoryCubit>(
          create: (_) =>
              AdminCategoryCubit(adminCatalogRepository)..loadCategories(),
          child: AdminCategoryListPage(
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.adminCatalog),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.adminCatalogNew,
        builder: (context, _) => BlocProvider<AdminProductFormCubit>(
          create: (_) =>
              AdminProductFormCubit(adminCatalogRepository)..initializeCreate(),
          child: AdminProductFormPage(
            isEditMode: false,
            imagePickerService: productImagePickerService,
            onBack: (hasChanges) => context.canPop()
                ? context.pop(hasChanges)
                : context.go(AppRoutes.adminCatalog),
            onSaved: () {
              scaffoldMessengerKey?.currentState?.showSnackBar(
                const SnackBar(content: Text('Produk berhasil ditambahkan.')),
              );
              if (context.canPop()) {
                context.pop(true);
              } else {
                context.go(AppRoutes.adminCatalog);
              }
            },
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.adminCatalogEdit,
        builder: (context, state) {
          final productId = int.tryParse(state.pathParameters['id'] ?? '');
          if (productId == null || productId <= 0) {
            return _NotFoundPage(
              onBackHome: () => context.go(AppRoutes.adminCatalog),
            );
          }
          return BlocProvider<AdminProductFormCubit>(
            create: (_) => AdminProductFormCubit(adminCatalogRepository)
              ..initializeEdit(productId),
            child: AdminProductFormPage(
              isEditMode: true,
              editProductId: productId,
              imagePickerService: productImagePickerService,
              onBack: (hasChanges) => context.canPop()
                  ? context.pop(hasChanges)
                  : context.go(AppRoutes.adminCatalog),
              onSaved: () {
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(content: Text('Produk berhasil diperbarui.')),
                );
                if (context.canPop()) {
                  context.pop(true);
                } else {
                  context.go(AppRoutes.adminCatalog);
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.adminChangePassword,
        builder: (context, _) => _buildChangePasswordScreen(
          context: context,
          authRepository: authRepository,
          scaffoldMessengerKey: scaffoldMessengerKey,
          fallbackRoute: AppRoutes.admin,
        ),
      ),
    ];
  }

  static Widget _buildChangePasswordScreen({
    required BuildContext context,
    required AuthRepository authRepository,
    required GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    required String fallbackRoute,
  }) {
    return BlocProvider<ChangePasswordCubit>(
      create: (_) => ChangePasswordCubit(authRepository),
      child: ChangePasswordPage(
        onSuccess: () {
          scaffoldMessengerKey?.currentState?.showSnackBar(
            const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
          );
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(fallbackRoute);
          }
        },
      ),
    );
  }
}

class _SecondaryCustomerPage extends StatelessWidget {
  const _SecondaryCustomerPage({
    required this.title,
    required this.icon,
    required this.heading,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final IconData icon;
  final String heading;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(title),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: ShellPlaceholderView(
        icon: icon,
        title: heading,
        subtitle: subtitle,
      ),
    );
  }
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage({required this.onBackHome});

  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ShellPlaceholderView(
          icon: Icons.explore_off_outlined,
          title: 'Halaman Tidak Ditemukan',
          subtitle: 'Tautan yang kamu tuju tidak tersedia di aplikasi.',
          actionLabel: 'Kembali ke Beranda',
          onAction: onBackHome,
        ),
      ),
    );
  }
}
