import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

import '../fixtures/cart_checkout_fixtures.dart';
import '../fixtures/vouchers_fixtures.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

ResponseBody _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: const {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('Vouchers models & repository', () {
    test('OwnerVoucherModel & CheckoutVoucherValidationModel mem-parse DTO openapi.json', () {
      final owner = OwnerVoucherModel.fromJson(VouchersFixtures.ownerVoucherPercentJson);
      expect(owner.id, 11);
      expect(owner.code, 'HEMAT15');
      expect(owner.discountType, VoucherDiscountType.percentage);
      expect(owner.discountValue, 15);
      expect(owner.maxDiscountAmount, 30000);
      expect(owner.isActive, false);
      expect(owner.isExpired, false);

      final validationData =
          VouchersFixtures.checkoutValidationEnvelope['data'] as Map<String, dynamic>;
      final validation = CheckoutVoucherValidationModel.fromJson(validationData);
      expect(validation.valid, true);
      expect(validation.voucher.code, 'PANEN20K');
      expect(validation.discountAmount, 20000);
      expect(validation.estimatedTotalBeforeDiscount, 142000);
      expect(validation.estimatedTotalAfterDiscount, 122000);
    });

    test('VoucherUpsertInput.toJson mengunci uppercase code, UTC ISO-8601, dan null max_discount_amount untuk fixed', () {
      final input = VoucherUpsertInput(
        code: '  panen_baru  ',
        name: 'Promo Baru',
        description: '  ',
        discountType: VoucherDiscountType.fixed,
        discountValue: 15000,
        maxDiscountAmount: 50000,
        minPurchase: 100000,
        quota: 25,
        startsAt: DateTime.utc(2026, 12, 1, 0, 0),
        expiresAt: DateTime.utc(2026, 12, 31, 16, 59, 59),
        isActive: true,
      );

      final json = input.toJson();
      expect(json['code'], 'PANEN_BARU');
      expect(json['description'], isNull);
      expect(json['discount_type'], 'fixed');
      expect(json['max_discount_amount'], isNull);
      expect(json['starts_at'], '2026-12-01T00:00:00.000Z');
      expect(json['expires_at'], '2026-12-31T16:59:59.000Z');
      expect(json['is_active'], true);
    });

    test('VouchersRepositoryImpl memanggil endpoint owner vouchers & memetakan ConflictFailure 409', () async {
      final calls = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      dio.httpClientAdapter = _MockAdapter((options) async {
        calls.add(options);
        if (options.method == 'GET' && options.path == '/admin/owner/vouchers') {
          return _jsonResponse(VouchersFixtures.ownerVoucherListEnvelope);
        }
        if (options.method == 'PATCH' && options.path == '/admin/owner/vouchers/11/toggle') {
          return _jsonResponse({
            'success': true,
            'message': 'Status voucher diperbarui.',
            'data': {
              ...VouchersFixtures.ownerVoucherPercentJson,
              'is_active': true,
            },
          });
        }
        if (options.method == 'PUT' && options.path == '/admin/owner/vouchers/10') {
          return _jsonResponse(
            {
              'success': false,
              'message': 'Kode voucher tidak dapat diubah karena sudah dipakai pada transaksi.',
              'error_code': 'VOUCHER_CODE_IMMUTABLE',
            },
            statusCode: 409,
          );
        }
        return _jsonResponse({'success': false}, statusCode: 404);
      });

      final repo = VouchersRepositoryImpl(VouchersRemoteDatasource(dio));

      final listResult = await repo.listOwnerVouchers(
        status: OwnerVoucherFilter.active,
        search: 'panen',
        page: 2,
      );
      expect(listResult, isA<ApiSuccess<PaginatedOwnerVouchers>>());
      expect(calls.first.queryParameters, {
        'page': 2,
        'per_page': 20,
        'status': 'active',
        'q': 'panen',
      });

      final toggleResult = await repo.toggleVoucher(id: 11, isActive: true);
      expect(toggleResult, isA<ApiSuccess<OwnerVoucher>>());
      expect((toggleResult as ApiSuccess<OwnerVoucher>).data.isActive, true);
      expect(calls[1].data, {'is_active': true});

      final updateErr = await repo.updateVoucher(
        id: 10,
        input: VoucherUpsertInput(
          code: 'UBAHKODE',
          name: 'Update',
          discountType: VoucherDiscountType.fixed,
          discountValue: 10000,
          minPurchase: 0,
          quota: 10,
          startsAt: DateTime.utc(2026, 12, 1),
          expiresAt: DateTime.utc(2026, 12, 31),
          isActive: true,
        ),
      );
      expect(updateErr, isA<ApiError<OwnerVoucher>>());
      final failure = (updateErr as ApiError<OwnerVoucher>).failure;
      expect(failure, isA<ServerFailure>());
      expect(failure.statusCode, 409);
      expect(
        failure.message,
        'Kode voucher tidak dapat diubah karena sudah dipakai pada transaksi.',
      );
    });
  });

  group('CartCheckout voucher API', () {
    test('validateVoucher & checkout mengirim snake_case payload & voucher_code saat non-kosong', () async {
      final calls = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      dio.httpClientAdapter = _MockAdapter((options) async {
        calls.add(options);
        if (options.path == '/checkout/validate-voucher') {
          return _jsonResponse(VouchersFixtures.checkoutValidationEnvelope);
        }
        if (options.path == '/checkout') {
          return _jsonResponse({'success': true, 'data': CartCheckoutFixtures.orderExpeditionJson});
        }
        return _jsonResponse({'success': false}, statusCode: 404);
      });

      final repo = CartCheckoutRepositoryImpl(CartCheckoutRemoteDatasource(dio));

      final res = await repo.validateVoucher(
        code: ' panen20k ',
        subtotal: 125000,
        shippingCost: 12000,
        protectivePackagingFee: 5000,
      );
      expect(res, isA<ApiSuccess<CheckoutVoucherValidation>>());
      expect(calls[0].data, {
        'code': 'PANEN20K',
        'subtotal': 125000,
        'shipping_cost': 12000,
        'protective_packaging_fee': 5000,
      });

      await repo.checkout(
        const CheckoutSubmitInput(
          mode: CheckoutMode.cart,
          fulfillmentMethod: FulfillmentMethod.expedition,
          cartItemIds: [101],
          addressId: 1,
          courierCode: 'jne',
          courierService: 'REG',
          voucherCode: ' panen20k ',
        ),
      );
      final bodyWithVoucher = calls[1].data as Map<String, dynamic>;
      expect(bodyWithVoucher['voucher_code'], 'PANEN20K');

      await repo.checkout(
        const CheckoutSubmitInput(
          mode: CheckoutMode.cart,
          fulfillmentMethod: FulfillmentMethod.pickup,
          cartItemIds: [101],
          voucherCode: '   ',
        ),
      );
      final bodyWithoutVoucher = calls[2].data as Map<String, dynamic>;
      expect(bodyWithoutVoucher.containsKey('voucher_code'), false);
    });
  });
}
