import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_state.dart';

class AddressListCubit extends Cubit<AddressListState> {
  AddressListCubit(this._repository) : super(const AddressListInitial());

  final AddressRepository _repository;

  @visibleForTesting
  void emitForTest(AddressListState newState) => emit(newState);

  Future<void> loadAddresses() async {
    emit(const AddressListLoading());
    final result = await _repository.listAddresses();
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<List<UserAddress>>(:final data):
        emit(AddressListLoaded(addresses: data));
      case ApiError<List<UserAddress>>(:final failure):
        emit(AddressListFailure(failure));
    }
  }

  Future<void> setDefaultAddress(int addressId) async {
    final current = state;
    if (current is! AddressListLoaded || current.mutatingAddressId != null) {
      return;
    }

    emit(current.copyWith(
      mutatingAddressId: addressId,
      clearMutationFailure: true,
    ));

    final result = await _repository.setDefaultAddress(addressId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<UserAddress>():
        await _reloadAfterMutation();
      case ApiError<UserAddress>(:final failure):
        if (failure.statusCode == 404 || failure.code == 'NOT_FOUND') {
          await _reloadAfterMutation(fallbackFailure: failure);
        } else {
          emit(current.copyWith(
            clearMutating: true,
            mutationFailure: failure,
          ));
        }
    }
  }

  Future<void> deleteAddress(int addressId) async {
    final current = state;
    if (current is! AddressListLoaded || current.mutatingAddressId != null) {
      return;
    }

    emit(current.copyWith(
      mutatingAddressId: addressId,
      clearMutationFailure: true,
    ));

    final result = await _repository.deleteAddress(addressId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        await _reloadAfterMutation();
      case ApiError<void>(:final failure):
        if (failure.statusCode == 404 || failure.code == 'NOT_FOUND') {
          await _reloadAfterMutation(fallbackFailure: failure);
        } else {
          emit(current.copyWith(
            clearMutating: true,
            mutationFailure: failure,
          ));
        }
    }
  }

  Future<void> _reloadAfterMutation({AppFailure? fallbackFailure}) async {
    final reload = await _repository.listAddresses();
    if (isClosed) {
      return;
    }

    switch (reload) {
      case ApiSuccess<List<UserAddress>>(:final data):
        emit(AddressListLoaded(
          addresses: data,
          mutationFailure: fallbackFailure,
        ));
      case ApiError<List<UserAddress>>(:final failure):
        emit(AddressListFailure(failure));
    }
  }
}
