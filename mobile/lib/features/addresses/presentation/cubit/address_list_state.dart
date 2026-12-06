import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

sealed class AddressListState extends Equatable {
  const AddressListState();

  @override
  List<Object?> get props => [];
}

final class AddressListInitial extends AddressListState {
  const AddressListInitial();
}

final class AddressListLoading extends AddressListState {
  const AddressListLoading();
}

final class AddressListLoaded extends AddressListState {
  const AddressListLoaded({
    required this.addresses,
    this.mutatingAddressId,
    this.mutationFailure,
  });

  final List<UserAddress> addresses;
  final int? mutatingAddressId;
  final AppFailure? mutationFailure;

  bool get isAtMaxLimit => addresses.length >= 10;

  AddressListLoaded copyWith({
    List<UserAddress>? addresses,
    int? mutatingAddressId,
    bool clearMutating = false,
    AppFailure? mutationFailure,
    bool clearMutationFailure = false,
  }) {
    return AddressListLoaded(
      addresses: addresses ?? this.addresses,
      mutatingAddressId:
          clearMutating ? null : (mutatingAddressId ?? this.mutatingAddressId),
      mutationFailure: clearMutationFailure
          ? null
          : (mutationFailure ?? this.mutationFailure),
    );
  }

  @override
  List<Object?> get props => [addresses, mutatingAddressId, mutationFailure];
}

final class AddressListFailure extends AddressListState {
  const AddressListFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
