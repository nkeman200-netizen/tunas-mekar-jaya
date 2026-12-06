import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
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

    if (method == FulfillmentMethod.pickup) {
      emit(
        state.copyWith(
          fulfillmentMethod: FulfillmentMethod.pickup,
          isLoadingRates: false,
          clearShippingFailure: true,
          clearSubmitFailure: true,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        fulfillmentMethod: FulfillmentMethod.expedition,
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

    emit(
      state.copyWith(
        selectedAddress: address,
        handlingNotes: nextNotes,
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
      case ApiError(:final failure):
        emit(
          state.copyWith(
            isLoadingRates: false,
            clearShippingRates: true,
            clearSelectedRate: true,
            shippingFailure: failure,
          ),
        );
    }
  }

  void selectShippingRate(ShippingRateOption rate) {
    emit(state.copyWith(selectedRate: rate, clearSubmitFailure: true));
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
