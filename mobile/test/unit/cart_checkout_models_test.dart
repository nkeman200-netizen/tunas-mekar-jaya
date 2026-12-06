import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

import '../fixtures/cart_checkout_fixtures.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  group('CartCheckoutModels JSON parsing & Datasource URI (E2-S4b)', () {
    test('CartModel parses items, totalQuantity, and subtotal accurately', () {
      final cart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);

      expect(cart.totalItems, 2);
      expect(cart.totalQuantity, 3);
      expect(cart.subtotal, 405000);
      expect(cart.items.first.id, 101);
      expect(cart.items.first.butuhKemasanProtektif, isTrue);
      expect(cart.items.first.isAvailable, isTrue);
      expect(cart.items.last.butuhKemasanProtektif, isFalse);
    });

    test('ShippingRatesResponseModel parses district rates & protective units', () {
      final res = ShippingRatesResponseModel.fromJson(
        CartCheckoutFixtures.shippingRatesJson,
      );

      expect(res.originSubdistrictId, 1234);
      expect(res.destinationSubdistrictId, 5678);
      expect(res.totalWeightGrams, 1600);
      expect(res.protectivePackagingUnitCount, 2);
      expect(res.protectivePackagingFee, 20000);
      expect(res.rates, hasLength(2));
      expect(res.rates.first.courierCode, 'jne');
      expect(res.rates.first.service, 'REG');
      expect(res.rates.first.cost, 18000);
    });

    test('OrderModel parses OrderShippingAddress (10 fields) & OrderItem without UserAddressModel', () {
      final order = OrderModel.fromJson(
        CartCheckoutFixtures.orderExpeditionJson,
      );

      expect(order.orderCode, 'TMJ-20261207-A1B2C3D4');
      expect(order.fulfillmentMethod, 'expedition');
      expect(order.totalAmount, 408000);
      expect(order.shippingAddress, isNotNull);
      expect(order.shippingAddress!.recipientName, 'Rina Sari');
      expect(order.shippingAddress!.subdistrictName, 'Purwokerto Utara');
      expect(order.items, hasLength(1));
      expect(order.items.first.linePackagingFee, 20000);
    });

    test('CartCheckoutRemoteDatasource calls relative paths without double /api/v1 prefix', () async {
      final dio = _MockDio();
      final ds = CartCheckoutRemoteDatasource(dio);

      when(() => dio.get<dynamic>('/cart')).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/cart'),
          statusCode: 200,
          data: {'status': 'success', 'data': CartCheckoutFixtures.cartLoadedJson},
        ),
      );
      when(() => dio.post<dynamic>('/checkout', data: any(named: 'data')))
          .thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/checkout'),
          statusCode: 201,
          data: {
            'status': 'success',
            'data': CartCheckoutFixtures.orderExpeditionJson,
          },
        ),
      );

      final cart = await ds.getCart();
      expect(cart.totalQuantity, 3);
      verify(() => dio.get<dynamic>('/cart')).called(1);

      final order = await ds.checkout(
        const CheckoutSubmitInput(
          mode: CheckoutMode.buyNow,
          fulfillmentMethod: FulfillmentMethod.pickup,
          productId: 10,
          quantity: 1,
        ),
      );
      expect(order.orderCode, 'TMJ-20261207-A1B2C3D4');
      verify(() => dio.post<dynamic>('/checkout', data: any(named: 'data')))
          .called(1);
    });
  });
}
