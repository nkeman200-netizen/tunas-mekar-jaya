import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/cart_page.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/checkout_page.dart';

import '../fixtures/cart_checkout_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late _MockCartCheckoutRepository cartRepo;
  late _MockAddressRepository addrRepo;
  late CartSummary sampleCart;
  late ShippingRatesResponse sampleRates;

  setUpAll(() async {
    await loadAppFontsForGolden();
    registerFallbackValue(
      const ShippingRatesQuery(
        addressId: 1,
        mode: CheckoutMode.cart,
        cartItemIds: [101],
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
  });

  testWidgets('Golden: CartPage populated (402x874 Light Mode)', (tester) async {
    configureGoldenViewport(tester);
    when(() => cartRepo.getCart()).thenAnswer((_) async => ApiSuccess(sampleCart));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<CartCubit>(
          create: (_) => CartCubit(cartRepo)..loadCart(),
          child: CartPage(
            onBack: () {},
            onExplore: () {},
            onCheckout: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/cart_page_loaded.png'),
    );
  });

  testWidgets('Golden: CheckoutPage expedition (402x874 Light Mode)',
      (tester) async {
    configureGoldenViewport(tester);
    when(() => addrRepo.listAddresses()).thenAnswer(
      (_) async => const ApiSuccess([CartCheckoutFixtures.addressPrimary]),
    );
    when(() => cartRepo.calculateShippingRates(any()))
        .thenAnswer((_) async => ApiSuccess(sampleRates));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<CheckoutCubit>(
          create: (_) => CheckoutCubit(
            cartCheckoutRepository: cartRepo,
            addressRepository: addrRepo,
            args: CheckoutArgs.cart(items: [sampleCart.items.first]),
          )..initialize(),
          child: CheckoutPage(
            onBack: () {},
            onAddAddress: () async => false,
            onOrderCreated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/checkout_page_expedition.png'),
    );
  });
}
