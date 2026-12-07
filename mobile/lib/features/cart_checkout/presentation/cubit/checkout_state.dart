import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

class CheckoutState extends Equatable {
  const CheckoutState({
    required this.args,
    this.fulfillmentMethod = FulfillmentMethod.expedition,
    this.addresses = const [],
    this.selectedAddress,
    this.isLoadingAddresses = false,
    this.addressFailure,
    this.shippingRates,
    this.selectedRate,
    this.isLoadingRates = false,
    this.shippingFailure,
    this.handlingNotes = '',
    this.isHandlingNotesEdited = false,
    this.appliedVoucher,
    this.isValidatingVoucher = false,
    this.voucherFailure,
    this.isSubmitting = false,
    this.submitFailure,
  });

  final CheckoutArgs args;
  final FulfillmentMethod fulfillmentMethod;
  final List<UserAddress> addresses;
  final UserAddress? selectedAddress;
  final bool isLoadingAddresses;
  final AppFailure? addressFailure;
  final ShippingRatesResponse? shippingRates;
  final ShippingRateOption? selectedRate;
  final bool isLoadingRates;
  final AppFailure? shippingFailure;
  final String handlingNotes;
  final bool isHandlingNotesEdited;
  final CheckoutVoucherValidation? appliedVoucher;
  final bool isValidatingVoucher;
  final AppFailure? voucherFailure;
  final bool isSubmitting;
  final AppFailure? submitFailure;

  int get subtotal => args.subtotal;

  int get shippingCost =>
      fulfillmentMethod == FulfillmentMethod.pickup ? 0 : (selectedRate?.cost ?? 0);

  bool get isProtectiveFeeKnown =>
      fulfillmentMethod == FulfillmentMethod.pickup || shippingRates != null;

  int get protectivePackagingFee =>
      fulfillmentMethod == FulfillmentMethod.pickup
          ? 0
          : (shippingRates?.protectivePackagingFee ?? 0);

  int get discountAmount => appliedVoucher?.discountAmount ?? 0;

  int get totalAmount {
    final baseTotal = subtotal + shippingCost + protectivePackagingFee;
    if (baseTotal <= 0) {
      return 0;
    }
    return math.max(1, baseTotal - discountAmount);
  }

  bool get canSubmit {
    if (isSubmitting || isValidatingVoucher || args.items.isEmpty) {
      return false;
    }
    if (fulfillmentMethod == FulfillmentMethod.pickup) {
      return true;
    }
    return selectedAddress != null &&
        selectedRate != null &&
        !isLoadingAddresses &&
        !isLoadingRates;
  }

  CheckoutState copyWith({
    FulfillmentMethod? fulfillmentMethod,
    List<UserAddress>? addresses,
    UserAddress? selectedAddress,
    bool clearSelectedAddress = false,
    bool? isLoadingAddresses,
    AppFailure? addressFailure,
    bool clearAddressFailure = false,
    ShippingRatesResponse? shippingRates,
    bool clearShippingRates = false,
    ShippingRateOption? selectedRate,
    bool clearSelectedRate = false,
    bool? isLoadingRates,
    AppFailure? shippingFailure,
    bool clearShippingFailure = false,
    String? handlingNotes,
    bool? isHandlingNotesEdited,
    CheckoutVoucherValidation? appliedVoucher,
    bool clearAppliedVoucher = false,
    bool? isValidatingVoucher,
    AppFailure? voucherFailure,
    bool clearVoucherFailure = false,
    bool? isSubmitting,
    AppFailure? submitFailure,
    bool clearSubmitFailure = false,
  }) {
    return CheckoutState(
      args: args,
      fulfillmentMethod: fulfillmentMethod ?? this.fulfillmentMethod,
      addresses: addresses ?? this.addresses,
      selectedAddress: clearSelectedAddress
          ? null
          : (selectedAddress ?? this.selectedAddress),
      isLoadingAddresses: isLoadingAddresses ?? this.isLoadingAddresses,
      addressFailure:
          clearAddressFailure ? null : (addressFailure ?? this.addressFailure),
      shippingRates:
          clearShippingRates ? null : (shippingRates ?? this.shippingRates),
      selectedRate:
          clearSelectedRate ? null : (selectedRate ?? this.selectedRate),
      isLoadingRates: isLoadingRates ?? this.isLoadingRates,
      shippingFailure: clearShippingFailure
          ? null
          : (shippingFailure ?? this.shippingFailure),
      handlingNotes: handlingNotes ?? this.handlingNotes,
      isHandlingNotesEdited:
          isHandlingNotesEdited ?? this.isHandlingNotesEdited,
      appliedVoucher: clearAppliedVoucher
          ? null
          : (appliedVoucher ?? this.appliedVoucher),
      isValidatingVoucher: isValidatingVoucher ?? this.isValidatingVoucher,
      voucherFailure:
          clearVoucherFailure ? null : (voucherFailure ?? this.voucherFailure),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submitFailure:
          clearSubmitFailure ? null : (submitFailure ?? this.submitFailure),
    );
  }

  @override
  List<Object?> get props => [
        args,
        fulfillmentMethod,
        addresses,
        selectedAddress,
        isLoadingAddresses,
        addressFailure,
        shippingRates,
        selectedRate,
        isLoadingRates,
        shippingFailure,
        handlingNotes,
        isHandlingNotesEdited,
        appliedVoucher,
        isValidatingVoucher,
        voucherFailure,
        isSubmitting,
        submitFailure,
      ];
}
