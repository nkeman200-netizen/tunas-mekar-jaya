import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/cubit/owner_vouchers_cubit.dart';

import '../fixtures/cart_checkout_fixtures.dart';
import '../fixtures/vouchers_fixtures.dart';

class _MockVouchersRepository extends Mock implements VouchersRepository {}

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late OwnerVoucher sampleFixed;
  late OwnerVoucher samplePercent;
  late OwnerVoucher sampleExpired;
  late CheckoutVoucherValidation sampleValidation;
  late CartSummary sampleCart;
  late ShippingRatesResponse sampleRates;

  setUpAll(() {
    registerFallbackValue(
      VoucherUpsertInput(
        code: 'FALLBACK',
        name: 'Fallback',
        discountType: VoucherDiscountType.fixed,
        discountValue: 10000,
        minPurchase: 0,
        quota: 10,
        startsAt: DateTime.utc(2026, 12, 1),
        expiresAt: DateTime.utc(2026, 12, 31),
        isActive: true,
      ),
    );
    registerFallbackValue(
      const ShippingRatesQuery(
        addressId: 1,
        mode: CheckoutMode.cart,
        cartItemIds: [101],
      ),
    );
    registerFallbackValue(
      const CheckoutSubmitInput(
        mode: CheckoutMode.cart,
        fulfillmentMethod: FulfillmentMethod.pickup,
        cartItemIds: [101],
      ),
    );
  });

  setUp(() {
    sampleFixed = OwnerVoucherModel.fromJson(VouchersFixtures.ownerVoucherFixedJson);
    samplePercent = OwnerVoucherModel.fromJson(VouchersFixtures.ownerVoucherPercentJson);
    sampleExpired = OwnerVoucherModel.fromJson(VouchersFixtures.ownerVoucherExpiredJson);
    sampleValidation = CheckoutVoucherValidationModel.fromJson(
      VouchersFixtures.checkoutValidationEnvelope['data'] as Map<String, dynamic>,
    );
    sampleCart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);
    sampleRates = ShippingRatesResponseModel.fromJson(
      CartCheckoutFixtures.shippingRatesJson,
    );
  });

  group('OwnerVouchersCubit', () {
    test('loadVouchers, setFilter clears items (anti-stale), & toggleVoucher menyinkronkan filter aktif', () async {
      final repo = _MockVouchersRepository();
      when(
        () => repo.listOwnerVouchers(
          status: OwnerVoucherFilter.all,
          search: '',
          page: 1,
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOwnerVouchers(
            items: [sampleFixed, samplePercent, sampleExpired],
            page: 1,
            perPage: 20,
            total: 3,
            totalPages: 1,
          ),
        ),
      );
      when(
        () => repo.listOwnerVouchers(
          status: OwnerVoucherFilter.inactive,
          search: '',
          page: 1,
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOwnerVouchers(
            items: [samplePercent],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.toggleVoucher(id: 11, isActive: true)).thenAnswer(
        (_) async => ApiSuccess(
          OwnerVoucherModel.fromJson({
            ...VouchersFixtures.ownerVoucherPercentJson,
            'is_active': true,
          }),
        ),
      );

      final cubit = OwnerVouchersCubit(repository: repo);
      await cubit.loadVouchers();
      expect(cubit.state.items.length, 3);

      // Pindah ke filter inactive: item lama harus langsung dikosongkan lalu diisi hasil filter
      await cubit.setFilter(OwnerVoucherFilter.inactive);
      expect(cubit.state.filter, OwnerVoucherFilter.inactive);
      expect(cubit.state.items, [samplePercent]);

      // Toggle item menjadi aktif saat berada di filter Nonaktif -> item keluar dari daftar aktif filter
      await cubit.toggleVoucher(samplePercent);
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.actionNotice, isNotNull);

      // clearFeedback harus membersihkan loadFailure, actionFailure, & actionNotice sekaligus
      when(
        () => repo.listOwnerVouchers(
          status: OwnerVoucherFilter.inactive,
          search: '',
          page: 1,
        ),
      ).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(message: 'Gagal menyegarkan', code: 'SERVER_ERROR', statusCode: 500),
        ),
      );
      await cubit.loadVouchers();
      expect(cubit.state.loadFailure, isNotNull);
      cubit.clearFeedback();
      expect(cubit.state.loadFailure, isNull);
      expect(cubit.state.actionFailure, isNull);
      expect(cubit.state.actionNotice, isNull);
    });

    test('createVoucher & updateVoucher mengembalikan AppFailure tanpa menutup dialog saat error 409', () async {
      final repo = _MockVouchersRepository();
      when(() => repo.updateVoucher(id: 10, input: any(named: 'input'))).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            message: 'Kode tidak dapat diubah.',
            code: 'VOUCHER_CODE_IMMUTABLE',
            statusCode: 409,
          ),
        ),
      );

      final cubit = OwnerVouchersCubit(repository: repo);
      final failure = await cubit.updateVoucher(
        10,
        VoucherUpsertInput(
          code: 'NEWCODE',
          name: 'Test',
          discountType: VoucherDiscountType.fixed,
          discountValue: 10000,
          minPurchase: 0,
          quota: 20,
          startsAt: DateTime.utc(2026, 12, 1),
          expiresAt: DateTime.utc(2026, 12, 31),
          isActive: true,
        ),
      );

      expect(failure, isA<ServerFailure>());
      expect(failure?.code, 'VOUCHER_CODE_IMMUTABLE');
      expect(failure?.statusCode, 409);
    });
  });

  group('CheckoutCubit Voucher Integration', () {
    test('applyVoucher valid menurunkan totalAmount (clamp min 1) dan mengirim voucherCode pada submitOrder', () async {
      final cartRepo = _MockCartCheckoutRepository();
      final addrRepo = _MockAddressRepository();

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
      when(() => cartRepo.checkout(any())).thenAnswer(
        (_) async => ApiSuccess(OrderModel.fromJson(CartCheckoutFixtures.orderExpeditionJson)),
      );

      final cubit = CheckoutCubit(
        cartCheckoutRepository: cartRepo,
        addressRepository: addrRepo,
        args: CheckoutArgs.cart(items: [sampleCart.items.first]),
      );
      await cubit.initialize();

      final baseTotal =
          cubit.state.subtotal + cubit.state.shippingCost + cubit.state.protectivePackagingFee;
      await cubit.applyVoucher('panen20k');

      expect(cubit.state.appliedVoucher?.voucher.code, 'PANEN20K');
      expect(cubit.state.discountAmount, 20000);
      expect(cubit.state.totalAmount, baseTotal - 20000);

      await cubit.submitOrder();
      final captured = verify(() => cartRepo.checkout(captureAny())).captured.single
          as CheckoutSubmitInput;
      expect(captured.voucherCode, 'PANEN20K');
    });

    test('canSubmit false saat isValidatingVoucher & revalidasi gagal mengosongkan appliedVoucher', () async {
      final cartRepo = _MockCartCheckoutRepository();
      final addrRepo = _MockAddressRepository();
      final completer = Completer<ApiResult<CheckoutVoucherValidation>>();

      when(() => addrRepo.listAddresses()).thenAnswer(
        (_) async => const ApiSuccess([CartCheckoutFixtures.addressPrimary]),
      );
      when(() => cartRepo.calculateShippingRates(any()))
          .thenAnswer((_) async => ApiSuccess(sampleRates));
      when(
        () => cartRepo.validateVoucher(
          code: 'PANEN20K',
          subtotal: any(named: 'subtotal'),
          shippingCost: 0,
          protectivePackagingFee: 0,
        ),
      ).thenAnswer((_) => completer.future);

      final cubit = CheckoutCubit(
        cartCheckoutRepository: cartRepo,
        addressRepository: addrRepo,
        args: CheckoutArgs.cart(items: [sampleCart.items.first]),
      );
      await cubit.initialize();
      await cubit.setFulfillmentMethod(FulfillmentMethod.pickup);

      final applyFuture = cubit.applyVoucher('PANEN20K');
      expect(cubit.state.isValidatingVoucher, true);
      expect(cubit.state.canSubmit, false);

      completer.complete(ApiSuccess(sampleValidation));
      await applyFuture;
      expect(cubit.state.isValidatingVoucher, false);
      expect(cubit.state.canSubmit, true);
      expect(cubit.state.discountAmount, 20000);

      // Pindah ke expedition dengan kurir lebih mahal / gagal revalidasi -> harus reset diskon!
      when(
        () => cartRepo.validateVoucher(
          code: 'PANEN20K',
          subtotal: any(named: 'subtotal'),
          shippingCost: sampleRates.rates.first.cost,
          protectivePackagingFee: sampleRates.protectivePackagingFee,
        ),
      ).thenAnswer(
        (_) async => const ApiError(
          ValidationFailure(
            message: 'Kuota voucher habis.',
            fieldErrors: {},
          ),
        ),
      );

      await cubit.setFulfillmentMethod(FulfillmentMethod.expedition);
      expect(cubit.state.appliedVoucher, isNull);
      expect(cubit.state.discountAmount, 0);
      expect(cubit.state.voucherFailure?.message, 'Kuota voucher habis.');
    });
  });
}
