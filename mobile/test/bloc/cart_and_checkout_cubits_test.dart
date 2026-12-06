import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_state.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';

import '../fixtures/cart_checkout_fixtures.dart';

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late _MockCartCheckoutRepository cartCheckoutRepo;
  late _MockAddressRepository addressRepo;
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
    cartCheckoutRepo = _MockCartCheckoutRepository();
    addressRepo = _MockAddressRepository();
    sampleCart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);
    sampleRates = ShippingRatesResponseModel.fromJson(
      CartCheckoutFixtures.shippingRatesJson,
    );
    sampleOrder = OrderModel.fromJson(
      CartCheckoutFixtures.orderExpeditionJson,
    );
  });

  group('CartCubit (E2-S4b)', () {
    test('loadCart selects all available items & supports partial checkbox selection', () async {
      when(() => cartCheckoutRepo.getCart())
          .thenAnswer((_) async => ApiSuccess(sampleCart));

      final cubit = CartCubit(cartCheckoutRepo);
      await cubit.loadCart();

      expect(cubit.state.status, CartStatus.loaded);
      expect(cubit.state.totalBadgeQuantity, 3);
      expect(cubit.state.selectedIds, {101, 102});
      expect(cubit.state.selectedSubtotal, 405000);

      // Uncheck pupuk (102) -> hanya Monstera (101) terpilih
      cubit.toggleItemSelection(102);
      expect(cubit.state.selectedIds, {101});
      expect(cubit.state.selectedSubtotal, 370000);
      expect(cubit.state.isAllAvailableSelected, isFalse);

      cubit.toggleSelectAll();
      expect(cubit.state.selectedIds, {101, 102});
      expect(cubit.state.selectedSubtotal, 405000);
      await cubit.close();
    });

    test('addItem updates badge count & handles INSUFFICIENT_STOCK 409', () async {
      when(() => cartCheckoutRepo.addItem(productId: 10, quantity: 2))
          .thenAnswer((_) async => ApiSuccess(sampleCart));

      final cubit = CartCubit(cartCheckoutRepo);
      final ok = await cubit.addItem(productId: 10, quantity: 2);
      expect(ok, isTrue);
      expect(cubit.state.totalBadgeQuantity, 3);

      when(() => cartCheckoutRepo.addItem(productId: 10, quantity: 9))
          .thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            message: 'Stok produk tersisa 8 unit.',
            code: 'INSUFFICIENT_STOCK',
            statusCode: 409,
          ),
        ),
      );

      final fail = await cubit.addItem(productId: 10, quantity: 9);
      expect(fail, isFalse);
      expect(cubit.state.actionFailure?.code, 'INSUFFICIENT_STOCK');
      await cubit.close();
    });
  });

  group('CheckoutCubit (E2-S4b)', () {
    test('initialize loads addresses, selects primary, and loads shipping rates', () async {
      when(() => addressRepo.listAddresses()).thenAnswer(
        (_) async => const ApiSuccess([
          CartCheckoutFixtures.addressPrimary,
          CartCheckoutFixtures.addressSecondary,
        ]),
      );
      when(() => cartCheckoutRepo.calculateShippingRates(any()))
          .thenAnswer((_) async => ApiSuccess(sampleRates));

      final cubit = CheckoutCubit(
        cartCheckoutRepository: cartCheckoutRepo,
        addressRepository: addressRepo,
        args: CheckoutArgs.cart(items: [sampleCart.items.first]),
      );

      await cubit.initialize();

      expect(cubit.state.fulfillmentMethod, FulfillmentMethod.expedition);
      expect(cubit.state.selectedAddress?.id, 1);
      expect(cubit.state.shippingRates?.protectivePackagingFee, 20000);
      expect(cubit.state.selectedRate?.service, 'REG');
      expect(cubit.state.totalAmount, 370000 + 18000 + 20000);
      await cubit.close();
    });

    test('stale callback guard ignores slow Alamat A rate after switching to Alamat B or Pickup', () async {
      final slowCompleterA = Completer<ApiResult<ShippingRatesResponse>>();
      final fastRatesB = ShippingRatesResponse(
        originSubdistrictId: 1234,
        destinationSubdistrictId: 1234,
        totalWeightGrams: 1600,
        protectivePackagingUnitCount: 2,
        protectivePackagingFee: 20000,
        rates: const [
          ShippingRateOption(
            courierCode: 'sicepat',
            courierName: 'SiCepat',
            service: 'REG',
            description: 'Layanan Reguler',
            cost: 12000,
            etd: '1-2 day',
          ),
        ],
      );

      when(() => addressRepo.listAddresses()).thenAnswer(
        (_) async => const ApiSuccess([
          CartCheckoutFixtures.addressPrimary,
          CartCheckoutFixtures.addressSecondary,
        ]),
      );
      when(() => cartCheckoutRepo.calculateShippingRates(any())).thenAnswer((inv) {
        final q = inv.positionalArguments.first as ShippingRatesQuery;
        if (q.addressId == 1) {
          return slowCompleterA.future;
        }
        return Future.value(ApiSuccess(fastRatesB));
      });

      final cubit = CheckoutCubit(
        cartCheckoutRepository: cartCheckoutRepo,
        addressRepository: addressRepo,
        args: CheckoutArgs.cart(items: [sampleCart.items.first]),
      );

      // Mulai init (menembak request Alamat A yang lambat)
      final initFuture = cubit.initialize();
      await Future<void>.delayed(Duration.zero);

      // User cepat ganti ke Alamat B -> harus menang
      await cubit.selectAddress(CartCheckoutFixtures.addressSecondary);
      expect(cubit.state.selectedAddress?.id, 2);
      expect(cubit.state.selectedRate?.courierCode, 'sicepat');
      expect(cubit.state.selectedRate?.cost, 12000);

      // Baru kemudian respons lambat Alamat A tiba -> HARUS dibuang
      slowCompleterA.complete(ApiSuccess(sampleRates));
      await initFuture;

      expect(cubit.state.selectedAddress?.id, 2);
      expect(cubit.state.selectedRate?.courierCode, 'sicepat');
      expect(cubit.state.selectedRate?.cost, 12000);

      // Switch ke Pickup -> ongkir 0 & kemasan protektif 0 (RULE-4)
      await cubit.setFulfillmentMethod(FulfillmentMethod.pickup);
      expect(cubit.state.shippingCost, 0);
      expect(cubit.state.protectivePackagingFee, 0);
      expect(cubit.state.totalAmount, 370000);
      await cubit.close();
    });

    test('submitOrder sends clean pickup payload without address_id or courier', () async {
      when(() => addressRepo.listAddresses())
          .thenAnswer((_) async => const ApiSuccess([]));
      CheckoutSubmitInput? captured;
      when(() => cartCheckoutRepo.checkout(any())).thenAnswer((inv) async {
        captured = inv.positionalArguments.first as CheckoutSubmitInput;
        return ApiSuccess(sampleOrder);
      });

      final cubit = CheckoutCubit(
        cartCheckoutRepository: cartCheckoutRepo,
        addressRepository: addressRepo,
        args: CheckoutArgs.buyNow(
          product: CartCheckoutFixtures.samplePlant,
          quantity: 1,
        ),
      );

      await cubit.initialize();
      await cubit.setFulfillmentMethod(FulfillmentMethod.pickup);
      cubit.updateHandlingNotes('Ambil jam 4 sore');

      final order = await cubit.submitOrder();

      expect(order, isNotNull);
      expect(captured, isNotNull);
      expect(captured!.mode, CheckoutMode.buyNow);
      expect(captured!.fulfillmentMethod, FulfillmentMethod.pickup);
      expect(captured!.addressId, isNull);
      expect(captured!.courierCode, isNull);
      expect(captured!.courierService, isNull);
      expect(captured!.handlingNotes, 'Ambil jam 4 sore');
      await cubit.close();
    });
  });
}
