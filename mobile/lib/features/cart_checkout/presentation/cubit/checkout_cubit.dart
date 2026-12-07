import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_state.dart';

class CheckoutCubit extends Cubit<CheckoutState> {
  CheckoutCubit({
    required CartCheckoutRepository cartCheckoutRepository,
    required AddressRepository addressRepository,
    required CheckoutArgs args,
  })  : _cartCheckoutRepo = cartCheckoutRepository,
        _addressRepo = addressRepository,
        super(CheckoutState(args: args));

  final CartCheckoutRepository _cartCheckoutRepo;
  final AddressRepository _addressRepo;
  int _shippingRequestSeq = 0;
  int _addressRequestSeq = 0;
  int _voucherRequestSeq = 0;
  static final RegExp _voucherCodeRegex = RegExp(r'^[A-Z0-9_-]{3,40}$');

  Future<void> initialize() async {
    await reloadAddresses();
  }

  Future<void> reloadAddresses() async {
    final seq = ++_addressRequestSeq;
    emit(
      state.copyWith(
        isLoadingAddresses: true,
        clearAddressFailure: true,
      ),
    );

    final result = await _addressRepo.listAddresses();
    if (isClosed || seq != _addressRequestSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        UserAddress? nextAddress = state.selectedAddress;
        if (nextAddress != null) {
          nextAddress = data.where((a) => a.id == nextAddress!.id).firstOrNull;
        }
        nextAddress ??=
            data.where((a) => a.isDefault).firstOrNull ?? data.firstOrNull;

        final nextNotes = !state.isHandlingNotesEdited
            ? (nextAddress?.handlingNotes?.trim() ?? '')
            : state.handlingNotes;

        emit(
          state.copyWith(
            addresses: data,
            selectedAddress: nextAddress,
            clearSelectedAddress: nextAddress == null,
            isLoadingAddresses: false,
            handlingNotes: nextNotes,
          ),
        );

        if (state.fulfillmentMethod == FulfillmentMethod.expedition &&
            nextAddress != null) {
          await loadShippingRatesFor(nextAddress);
        }
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isLoadingAddresses: false,
            addressFailure: failure,
          ),
        );
    }
  }

  Future<void> setFulfillmentMethod(FulfillmentMethod method) async {
    if (state.fulfillmentMethod == method) {
      return;
    }
    _shippingRequestSeq++;
    _voucherRequestSeq++;

    if (method == FulfillmentMethod.pickup) {
      emit(
        state.copyWith(
          fulfillmentMethod: FulfillmentMethod.pickup,
          isLoadingRates: false,
          isValidatingVoucher: false,
          clearShippingFailure: true,
          clearSubmitFailure: true,
        ),
      );
      if (state.appliedVoucher != null) {
        await _runVoucherValidation(
          code: state.appliedVoucher!.voucher.code,
          isRevalidation: true,
        );
      }
      return;
    }

    emit(
      state.copyWith(
        fulfillmentMethod: FulfillmentMethod.expedition,
        isValidatingVoucher: false,
        clearShippingRates: true,
        clearSelectedRate: true,
        clearShippingFailure: true,
        clearSubmitFailure: true,
      ),
    );

    if (state.selectedAddress != null) {
      await loadShippingRatesFor(state.selectedAddress!);
    } else if (state.addresses.isEmpty && !state.isLoadingAddresses) {
      await reloadAddresses();
    }
  }

  Future<void> selectAddress(UserAddress address) async {
    final nextNotes = !state.isHandlingNotesEdited
        ? (address.handlingNotes?.trim() ?? '')
        : state.handlingNotes;

    if (state.fulfillmentMethod == FulfillmentMethod.expedition) {
      _voucherRequestSeq++;
    }

    emit(
      state.copyWith(
        selectedAddress: address,
        handlingNotes: nextNotes,
        isValidatingVoucher: false,
        clearShippingRates: true,
        clearSelectedRate: true,
        clearShippingFailure: true,
        clearSubmitFailure: true,
      ),
    );

    if (state.fulfillmentMethod == FulfillmentMethod.expedition) {
      await loadShippingRatesFor(address);
    }
  }

  Future<void> loadShippingRatesFor(UserAddress address) async {
    if (state.fulfillmentMethod != FulfillmentMethod.expedition ||
        state.args.items.isEmpty) {
      return;
    }

    final seq = ++_shippingRequestSeq;
    final targetAddressId = address.id;

    emit(
      state.copyWith(
        isLoadingRates: true,
        clearShippingFailure: true,
      ),
    );

    final query = state.args.mode == CheckoutMode.cart
        ? ShippingRatesQuery(
            addressId: targetAddressId,
            mode: CheckoutMode.cart,
            cartItemIds: state.args.cartItemIds,
          )
        : ShippingRatesQuery(
            addressId: targetAddressId,
            mode: CheckoutMode.buyNow,
            productId: state.args.items.first.productId,
            quantity: state.args.items.first.quantity,
          );

    final result = await _cartCheckoutRepo.calculateShippingRates(query);
    if (isClosed ||
        seq != _shippingRequestSeq ||
        state.fulfillmentMethod != FulfillmentMethod.expedition ||
        state.selectedAddress?.id != targetAddressId) {
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            shippingRates: data,
            selectedRate: data.rates.firstOrNull,
            clearSelectedRate: data.rates.isEmpty,
            isLoadingRates: false,
            clearShippingFailure: true,
          ),
        );
        if (state.appliedVoucher != null) {
          await _runVoucherValidation(
            code: state.appliedVoucher!.voucher.code,
            isRevalidation: true,
          );
        }
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isLoadingRates: false,
            clearShippingRates: true,
            clearSelectedRate: true,
            shippingFailure: failure,
          ),
        );
        if (state.appliedVoucher != null) {
          await _runVoucherValidation(
            code: state.appliedVoucher!.voucher.code,
            isRevalidation: true,
          );
        }
    }
  }

  Future<void> selectShippingRate(ShippingRateOption rate) async {
    if (state.selectedRate == rate) {
      return;
    }
    emit(state.copyWith(selectedRate: rate, clearSubmitFailure: true));
    if (state.appliedVoucher != null) {
      await _runVoucherValidation(
        code: state.appliedVoucher!.voucher.code,
        isRevalidation: true,
      );
    }
  }

  Future<void> applyVoucher(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      emit(
        state.copyWith(
          voucherFailure: const ValidationFailure(
            message: 'Masukkan kode voucher terlebih dahulu.',
            fieldErrors: {},
          ),
        ),
      );
      return;
    }
    if (!_voucherCodeRegex.hasMatch(code)) {
      emit(
        state.copyWith(
          voucherFailure: const ValidationFailure(
            message: 'Kode voucher harus 3-40 karakter (A-Z, 0-9, _, -) tanpa spasi.',
            fieldErrors: {},
          ),
        ),
      );
      return;
    }
    await _runVoucherValidation(code: code, isRevalidation: false);
  }

  Future<void> _runVoucherValidation({
    required String code,
    required bool isRevalidation,
  }) async {
    final seq = ++_voucherRequestSeq;
    final snapSubtotal = state.subtotal;
    final snapShipping = state.shippingCost;
    final snapProtective = state.protectivePackagingFee;

    emit(
      state.copyWith(
        isValidatingVoucher: true,
        clearVoucherFailure: true,
        clearSubmitFailure: true,
      ),
    );

    final result = await _cartCheckoutRepo.validateVoucher(
      code: code,
      subtotal: snapSubtotal,
      shippingCost: snapShipping,
      protectivePackagingFee: snapProtective,
    );

    if (isClosed || seq != _voucherRequestSeq) {
      return;
    }

    if (snapShipping != state.shippingCost ||
        snapProtective != state.protectivePackagingFee) {
      await _runVoucherValidation(code: code, isRevalidation: isRevalidation);
      return;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(
          state.copyWith(
            isValidatingVoucher: false,
            appliedVoucher: data,
            clearVoucherFailure: true,
          ),
        );
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isValidatingVoucher: false,
            clearAppliedVoucher: true,
            voucherFailure: failure,
          ),
        );
    }
  }

  void removeVoucher() {
    _voucherRequestSeq++;
    emit(
      state.copyWith(
        clearAppliedVoucher: true,
        isValidatingVoucher: false,
        clearVoucherFailure: true,
        clearSubmitFailure: true,
      ),
    );
  }

  void clearVoucherFailure() {
    emit(state.copyWith(clearVoucherFailure: true));
  }

  void updateHandlingNotes(String value) {
    emit(
      state.copyWith(
        handlingNotes: value,
        isHandlingNotesEdited: true,
      ),
    );
  }

  void clearSubmitFailure() {
    emit(state.copyWith(clearSubmitFailure: true));
  }

  Future<OrderSummary?> submitOrder() async {
    if (!state.canSubmit) {
      return null;
    }

    emit(state.copyWith(isSubmitting: true, clearSubmitFailure: true));

    final isExpedition = state.fulfillmentMethod == FulfillmentMethod.expedition;
    final trimmedNotes = state.handlingNotes.trim();

    final input = CheckoutSubmitInput(
      mode: state.args.mode,
      fulfillmentMethod: state.fulfillmentMethod,
      cartItemIds:
          state.args.mode == CheckoutMode.cart ? state.args.cartItemIds : null,
      productId: state.args.mode == CheckoutMode.buyNow
          ? state.args.items.first.productId
          : null,
      quantity: state.args.mode == CheckoutMode.buyNow
          ? state.args.items.first.quantity
          : null,
      addressId: isExpedition ? state.selectedAddress?.id : null,
      courierCode: isExpedition ? state.selectedRate?.courierCode : null,
      courierService: isExpedition ? state.selectedRate?.service : null,
      handlingNotes: trimmedNotes.isEmpty ? null : trimmedNotes,
      voucherCode: state.appliedVoucher?.voucher.code,
    );

    final result = await _cartCheckoutRepo.checkout(input);
    if (isClosed) {
      return null;
    }

    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(isSubmitting: false));
        return data;
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isSubmitting: false,
            submitFailure: failure,
          ),
        );
        return null;
    }
  }
}
