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
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/checkout_page.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/cubit/owner_vouchers_cubit.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/pages/admin_owner_vouchers_page.dart';

import '../fixtures/cart_checkout_fixtures.dart';
import '../fixtures/vouchers_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockVouchersRepository extends Mock implements VouchersRepository {}

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late _MockVouchersRepository vouchersRepo;
  late _MockCartCheckoutRepository cartRepo;
  late _MockAddressRepository addrRepo;
  late CartSummary sampleCart;
  late ShippingRatesResponse sampleRates;
  late CheckoutVoucherValidation sampleValidation;

  setUpAll(() async {
    await loadAppFontsForGolden();
    registerFallbackValue(OwnerVoucherFilter.all);
    registerFallbackValue(
      const ShippingRatesQuery(
        addressId: 1,
        mode: CheckoutMode.cart,
        cartItemIds: [101],
      ),
    );
  });

  setUp(() {
    vouchersRepo = _MockVouchersRepository();
    cartRepo = _MockCartCheckoutRepository();
    addrRepo = _MockAddressRepository();
    sampleCart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);
    sampleRates = ShippingRatesResponseModel.fromJson(
      CartCheckoutFixtures.shippingRatesJson,
    );
    sampleValidation = CheckoutVoucherValidationModel.fromJson(
      VouchersFixtures.checkoutValidationEnvelope['data'] as Map<String, dynamic>,
    );
  });

  testWidgets('Golden: AdminOwnerVouchersPage loaded (402x874 Light Mode)',
      (tester) async {
    configureGoldenViewport(tester);
    when(
      () => vouchersRepo.listOwnerVouchers(
        status: any(named: 'status'),
        search: any(named: 'search'),
        page: any(named: 'page'),
      ),
    ).thenAnswer(
      (_) async => ApiSuccess(
        PaginatedOwnerVouchersModel.fromRootJson(
          VouchersFixtures.ownerVoucherListEnvelope,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<OwnerVouchersCubit>(
          create: (_) =>
              OwnerVouchersCubit(repository: vouchersRepo)..loadVouchers(),
          child: AdminOwnerVouchersPage(onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/admin_owner_vouchers_page.png'),
    );
  });

  testWidgets('Golden: CheckoutPage voucher applied (402x874 Light Mode)',
      (tester) async {
    configureGoldenViewport(tester);
    when(() => addrRepo.listAddresses()).thenAnswer(
      (_) async => const ApiSuccess([CartCheckoutFixtures.addressPrimary]),
    );
    when(() => cartRepo.calculateShippingRates(any()))
        .thenAnswer((_) async => ApiSuccess(sampleRates));
    when(
      () => cartRepo.validateVoucher(
        code: 'PANEN20K',
        subtotal: any(named: 'subtotal'),
        shippingCost: any(named: 'shippingCost'),
        protectivePackagingFee: any(named: 'protectivePackagingFee'),
      ),
    ).thenAnswer((_) async => ApiSuccess(sampleValidation));

    final cubit = CheckoutCubit(
      cartCheckoutRepository: cartRepo,
      addressRepository: addrRepo,
      args: CheckoutArgs.cart(items: [sampleCart.items.first]),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: BlocProvider<CheckoutCubit>.value(
          value: cubit,
          child: CheckoutPage(
            onBack: () {},
            onAddAddress: () async => false,
            onOrderCreated: (_) {},
          ),
        ),
      ),
    );

    await cubit.initialize();
    await cubit.setFulfillmentMethod(FulfillmentMethod.pickup);
    await cubit.applyVoucher('PANEN20K');
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -180));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/checkout_page_voucher_applied.png'),
    );
    await cubit.close();
  });
}
