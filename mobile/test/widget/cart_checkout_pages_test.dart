import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/cart_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/checkout_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/order_created_page.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';

import '../fixtures/auth_responses.dart';
import '../fixtures/cart_checkout_fixtures.dart';

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockHealthRepository extends Mock implements HealthRepository {}

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

class _MemoryTokenStorage implements TokenStorage {
  _MemoryTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;
  int _epoch = 0;

  @override
  int get sessionEpoch => _epoch;

  @override
  Future<void> clearTokens() async {
    _epoch++;
    accessToken = null;
    refreshToken = null;
  }

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (_epoch != expectedEpoch) return false;
    accessToken = tokens.accessToken;
    refreshToken = tokens.refreshToken;
    return true;
  }

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _epoch++;
    accessToken = tokens.accessToken;
    refreshToken = tokens.refreshToken;
  }
}

void main() {
  late _MockCartCheckoutRepository cartRepo;
  late _MockAddressRepository addrRepo;
  late CartSummary sampleCart;
  late ShippingRatesResponse sampleRates;
  late OrderSummary sampleOrder;

  setUpAll(() {
    registerFallbackValue(
      const ShippingRatesQuery(
        addressId: 1,
        mode: CheckoutMode.cart,
        cartItemIds: [101],
      ),
    );
    registerFallbackValue(
      const CheckoutSubmitInput(
        mode: CheckoutMode.buyNow,
        fulfillmentMethod: FulfillmentMethod.pickup,
        productId: 10,
        quantity: 1,
      ),
    );
  });

  setUp(() {
    cartRepo = _MockCartCheckoutRepository();
    addrRepo = _MockAddressRepository();
    sampleCart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);
    sampleRates = ShippingRatesResponseModel.fromJson(
      CartCheckoutFixtures.shippingRatesJson,
    );
    sampleOrder = OrderModel.fromJson(
      CartCheckoutFixtures.orderExpeditionJson,
    );
  });

  testWidgets('CartPage partial checkbox updates subtotal & disables Checkout at 0',
      (tester) async {
    when(() => cartRepo.getCart()).thenAnswer((_) async => ApiSuccess(sampleCart));
    CheckoutArgs? submittedArgs;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<CartCubit>(
          create: (_) => CartCubit(cartRepo)..loadCart(),
          child: CartPage(
            onBack: () {},
            onExplore: () {},
            onCheckout: (args) => submittedArgs = args,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Checkout (2)'), findsOneWidget);
    expect(find.text('Rp405.000'), findsOneWidget);

    // Uncheck Pupuk (102)
    await tester.tap(find.byKey(const Key('cart_item_checkbox_102')));
    await tester.pumpAndSettle();
    expect(find.text('Checkout (1)'), findsOneWidget);
    expect(find.text('Rp370.000'), findsNWidgets(2)); // line_subtotal + footer

    // Uncheck Monstera (101) -> Checkout(0) disabled
    await tester.tap(find.byKey(const Key('cart_item_checkbox_101')));
    await tester.pumpAndSettle();
    expect(find.text('Checkout (0)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cart_select_all_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cart_checkout_btn')));
    expect(submittedArgs?.items, hasLength(2));
  });

  testWidgets('CheckoutPage toggles Expedition vs Pickup (no COD) & creates order',
      (tester) async {
    when(() => addrRepo.listAddresses()).thenAnswer(
      (_) async => const ApiSuccess([
        CartCheckoutFixtures.addressPrimary,
        CartCheckoutFixtures.addressSecondary,
      ]),
    );
    when(() => cartRepo.calculateShippingRates(any()))
        .thenAnswer((_) async => ApiSuccess(sampleRates));
    when(() => cartRepo.checkout(any()))
        .thenAnswer((_) async => ApiSuccess(sampleOrder));

    OrderSummary? createdOrder;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<CheckoutCubit>(
          create: (_) => CheckoutCubit(
            cartCheckoutRepository: cartRepo,
            addressRepository: addrRepo,
            args: CheckoutArgs.cart(items: [sampleCart.items.first]),
          )..initialize(),
          child: CheckoutPage(
            onBack: () {},
            onAddAddress: () async => false,
            onOrderCreated: (order) => createdOrder = order,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // No COD option allowed (RULE-3)
    expect(find.textContaining('COD'), findsNothing);
    expect(find.text('Pengiriman Ekspedisi'), findsOneWidget);
    expect(find.text('Ambil di Toko'), findsOneWidget);
    expect(find.text('JNE - REG'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Rp20.000'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rp20.000'), findsOneWidget); // protective fee
    expect(find.textContaining('Rp408.000'), findsWidgets);

    // Switch ke Ambil di Toko -> ongkir & kemasan jadi Rp0
    await tester.scrollUntilVisible(
      find.byKey(const Key('checkout_method_pickup')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('checkout_method_pickup')));
    await tester.pumpAndSettle();
    expect(find.text('Ambil di Toko Tunas Mekar Jaya'), findsOneWidget);
    expect(find.textContaining('Rp370.000'), findsWidgets);

    await tester.tap(find.byKey(const Key('checkout_submit_btn')));
    await tester.pumpAndSettle();
    expect(createdOrder?.orderCode, 'TMJ-20261207-A1B2C3D4');
  });

  testWidgets('GoRouter E2E: Product Detail + Keranjang updates AppBar badge & BuyNow opens Checkout',
      (tester) async {
    final authRepo = _MockAuthRepository();
    final healthRepo = _MockHealthRepository();
    final storefrontRepo = _MockStorefrontRepository();
    final tokenStorage = _MemoryTokenStorage(
      accessToken: AuthResponseFixtures.accessToken,
      refreshToken: AuthResponseFixtures.refreshToken,
    );
    final expiry = SessionExpiryNotifier();
    final customer = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);

    when(() => authRepo.fetchCurrentUser())
        .thenAnswer((_) async => ApiSuccess(customer));
    when(() => cartRepo.getCart()).thenAnswer(
      (_) async => ApiSuccess(
        CartModel.fromJson(CartCheckoutFixtures.cartEmptyJson),
      ),
    );
    when(() => cartRepo.addItem(productId: 10, quantity: 1))
        .thenAnswer((_) async => ApiSuccess(sampleCart));
    when(() => storefrontRepo.getHighlights()).thenAnswer(
      (_) async => const ApiSuccess(
        StorefrontHighlights(
          categories: [],
          popularProducts: [CartCheckoutFixtures.samplePlant],
          latestProducts: [],
          complementaryProducts: [],
          popularKeywords: [],
          growingMediumOptions: [],
        ),
      ),
    );
    when(() => storefrontRepo.getProductDetail('monstera-deliciosa')).thenAnswer(
      (_) async => const ApiSuccess(
        StorefrontProductDetail(
          product: CartCheckoutFixtures.samplePlant,
          favoriteCount: 5,
          relatedProducts: [],
        ),
      ),
    );
    when(() => addrRepo.listAddresses()).thenAnswer(
      (_) async => const ApiSuccess([CartCheckoutFixtures.addressPrimary]),
    );
    when(() => cartRepo.calculateShippingRates(any()))
        .thenAnswer((_) async => ApiSuccess(sampleRates));

    await tester.pumpWidget(
      TunasMekarJayaApp(
        healthRepository: healthRepo,
        authRepository: authRepo,
        storefrontRepository: storefrontRepo,
        addressRepository: addrRepo,
        cartCheckoutRepository: cartRepo,
        tokenStorage: tokenStorage,
        sessionExpiryNotifier: expiry,
        minSplashDuration: Duration.zero,
        initialLocation: AppRoutes.productDetailPath('monstera-deliciosa'),
      ),
    );
    await tester.pumpAndSettle();

    // Tap + Keranjang
    await tester.tap(find.byKey(const Key('product_detail_add_cart_btn')));
    await tester.pumpAndSettle();
    verify(() => cartRepo.addItem(productId: 10, quantity: 1)).called(1);

    // Tap Beli Sekarang -> masuk CheckoutPage langsung
    await tester.tap(find.byKey(const Key('product_detail_buy_now_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(find.text('Monstera Deliciosa Variegata'), findsOneWidget);

    await expiry.dispose();
  });

  testWidgets('OrderCreatedPage renders order summary and triggers navigation callbacks',
      (tester) async {
    var viewedOrders = false;
    var wentHome = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OrderCreatedPage(
          order: sampleOrder,
          onViewOrders: () => viewedOrders = true,
          onBackHome: () => wentHome = true,
        ),
      ),
    );

    expect(find.textContaining('TMJ-20261207-A1B2C3D4'), findsOneWidget);
    expect(find.textContaining('Rp408.000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('order_created_view_orders_btn')));
    await tester.tap(find.byKey(const Key('order_created_home_btn')));
    expect(viewedOrders, isTrue);
    expect(wentHome, isTrue);
  });
}
